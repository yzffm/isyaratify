import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/errors/app_exceptions.dart';
import '../models/attempt_model.dart';
import '../models/hand_landmark_model.dart';
import '../models/prediction_model.dart';
import '../services/classifier_service.dart';
import '../services/hand_tracking_service.dart';
import '../services/supabase_service.dart';
import '../services/sync_service.dart';

enum PracticeStatus { idle, initializing, ready, unavailable }

/// Mengoordinasikan [HandTrackingService], [ClassifierService],
/// [TemporalSmoother], dan pencatatan hasil latihan ke [SupabaseService].
class PracticeController extends ChangeNotifier {
  PracticeController(
    this._tracking, {
    ClassifierService? classifierService,
    SupabaseService? supabaseService,
    SyncService? syncService,
    String? initialTargetLetter,
    this.onAttemptRecorded,
  }) : _classifier = classifierService ?? ClassifierService(),
       _supabaseService = supabaseService,
       _syncService = syncService,
       _targetLetter = initialTargetLetter?.trim().toUpperCase();

  static const String genericErrorMessage =
      'Gagal menyiapkan pelacakan tangan. Silakan coba lagi.';

  final HandTrackingService _tracking;
  final ClassifierService _classifier;
  final SupabaseService? _supabaseService;
  final SyncService? _syncService;

  /// Callback opsional untuk menyegarkan controller global (Progress, Quest,
  /// Dictionary) segera setelah percobaan tercatat.
  final VoidCallback? onAttemptRecorded;

  TemporalSmoother _smoother = TemporalSmoother(
    windowSize: 7,
    minMajorityCount: 4,
    confidenceThreshold: 0.55,
  );

  PracticeStatus _status = PracticeStatus.idle;
  String? _message;
  String? _recoveryHint;
  bool _disposed = false;
  bool _pausedByLifecycle = false;

  StreamSubscription<HandLandmarkFrame>? _frameSubscription;
  HandLandmarkFrame? _latestFrame;
  GesturePrediction? _latestPrediction;
  AttemptSubmissionResult? _lastSubmissionResult;
  String? _targetLetter;
  int _sessionAttempts = 0;
  int _sessionCorrect = 0;
  int _sessionXpEarned = 0;
  int _celebrationNonce = 0;
  bool _lastCelebrationIsBig = false;
  DateTime? _lastFrameAt;
  double _currentFps = 0.0;

  PracticeStatus get status => _status;

  /// Pesan yang dapat ditampilkan ke pengguna bila [status] bukan `ready`.
  String? get message => _message;
  String? get recoveryHint => _recoveryHint;

  HandLandmarkFrame? get latestFrame => _latestFrame;
  GesturePrediction? get latestPrediction => _latestPrediction;
  AttemptSubmissionResult? get lastSubmissionResult => _lastSubmissionResult;
  String? get targetLetter => _targetLetter;
  bool get isTargetPractice =>
      _targetLetter != null && _targetLetter!.isNotEmpty;
  int get detectedHandCount => _latestFrame?.handCount ?? 0;
  bool get hasAnyHand => _latestFrame?.hasAnyHand ?? false;
  int get sessionAttempts => _sessionAttempts;
  int get sessionCorrect => _sessionCorrect;
  int get sessionXpEarned => _sessionXpEarned;
  double get confidenceThreshold => _classifier.metadata.confidenceThreshold;
  double get currentFps => _currentFps;
  int get celebrationNonce => _celebrationNonce;
  bool get lastCelebrationIsBig => _lastCelebrationIsBig;

  Widget buildCameraPreview(BuildContext context) {
    return _tracking.buildPreview(context);
  }

  /// Meneruskan preferensi pratinjau (mirror & overlay) ke adapter kamera bila
  /// didukung oleh platform.
  void applyDisplayOptions({
    required bool mirrorPreview,
    required bool showLandmarkOverlay,
  }) {
    final tracking = _tracking;
    if (tracking is HandTrackingDisplayConfigurable) {
      tracking.applyDisplayOptions(
        mirrorPreview: mirrorPreview,
        showLandmarkOverlay: showLandmarkOverlay,
      );
    }
  }

  void setTargetLetter(String? letter) {
    if (_disposed) return;
    final normalized = (letter == null || letter.trim().isEmpty)
        ? null
        : letter.trim().toUpperCase();
    if (_targetLetter == normalized) return;
    _targetLetter = normalized;
    _smoother.clear();
    notifyListeners();
  }

  Future<void> initialize() async {
    if (_disposed ||
        _status == PracticeStatus.initializing ||
        _status == PracticeStatus.ready) {
      return;
    }
    _recoveryHint = null;
    _set(PracticeStatus.initializing);
    try {
      await _tracking.initialize();
      if (_disposed) {
        await _stopAndDispose();
        return;
      }

      if (!_classifier.isInitialized) {
        await _classifier.initialize();
      }
      if (_disposed) {
        await _stopAndDispose();
        return;
      }

      if (!_classifier.hasTrainedWeights) {
        await _tracking.stop();
        const modelErr = HandTrackingException(
          'Model klasifikasi alfabet tidak ditemukan atau gagal dimuat.',
          code: HandTrackingErrorCode.modelLoadFailed,
        );
        _recoveryHint = modelErr.recoveryHint;
        _set(PracticeStatus.unavailable, modelErr.message);
        return;
      }

      final meta = _classifier.metadata;
      final window = meta.smoothingWindow.clamp(1, 15);
      final majority = ((window / 2).floor() + 1).clamp(1, window);
      _smoother = TemporalSmoother(
        windowSize: window,
        minMajorityCount: majority,
        confidenceThreshold: meta.confidenceThreshold,
      );

      _subscribeToFrames();
      _set(PracticeStatus.ready);
    } on HandTrackingException catch (e) {
      _recoveryHint = e.recoveryHint;
      _set(PracticeStatus.unavailable, e.message);
    } catch (e, st) {
      debugPrint('PracticeController.initialize unexpected error: $e\n$st');
      _set(PracticeStatus.unavailable, genericErrorMessage);
    }
  }

  void _subscribeToFrames() {
    _frameSubscription?.cancel();
    _frameSubscription = _tracking.start().listen(
      _onLandmarkFrame,
      onError: (Object error) {
        if (_disposed) return;
        if (error is HandTrackingException) {
          _recoveryHint = error.recoveryHint;
          _set(PracticeStatus.unavailable, error.message);
        } else {
          _set(PracticeStatus.unavailable, genericErrorMessage);
        }
      },
    );
  }

  void _onLandmarkFrame(HandLandmarkFrame frame) {
    if (_disposed || _status != PracticeStatus.ready) return;

    final now = frame.timestamp;
    final prevAt = _lastFrameAt;
    if (prevAt != null) {
      final dtMs = now.difference(prevAt).inMilliseconds;
      if (dtMs > 0 && dtMs < 5000) {
        final instantFps = 1000.0 / dtMs;
        _currentFps = _currentFps <= 0
            ? instantFps
            : (_currentFps * 0.8) + (instantFps * 0.2);
      }
    }
    _lastFrameAt = now;

    final hadHand = _latestFrame?.hasAnyHand ?? false;
    final hadPrediction = _latestPrediction != null;
    _latestFrame = frame;

    final rawPrediction = _classifier.predictFrame(
      frame,
      preferredTargetLetter: _targetLetter,
    );
    if (rawPrediction == null) {
      _smoother.clear();
      _latestPrediction = null;
      // Hindari rebuild UI berulang pada frame kosong berturut-turut.
      if (hadHand || hadPrediction) {
        notifyListeners();
      }
      return;
    }

    final smoothed = _smoother.add(rawPrediction);
    _latestPrediction = smoothed;

    if (_smoother.consumeAttemptEligibility(smoothed)) {
      unawaited(_recordStablePrediction(smoothed));
    }

    notifyListeners();
  }

  Future<AttemptSubmissionResult?> submitManualCheck({
    required String predictedLetter,
    double confidence = 0.85,
    int inferenceTimeMs = 12,
  }) async {
    final prediction = GesturePrediction(
      letter: predictedLetter.toUpperCase(),
      score: confidence,
      isStable: true,
      timestamp: DateTime.now(),
      inferenceMs: inferenceTimeMs,
    );
    _latestPrediction = prediction;
    notifyListeners();
    return _recordStablePrediction(prediction);
  }

  Future<AttemptSubmissionResult?> _recordStablePrediction(
    GesturePrediction prediction,
  ) async {
    if (_disposed) return null;

    final target = _targetLetter;
    final isCorrect = target == null || target.isEmpty
        ? true
        : prediction.letter.toUpperCase() == target.toUpperCase();

    final supabase = _supabaseService;
    final userId = supabase?.currentSession?.userId ?? 'demo-user';

    final attempt = PracticeAttemptModel(
      id: 'attempt-${DateTime.now().millisecondsSinceEpoch}',
      userId: userId,
      targetLetter: target,
      predictedLetter: prediction.letter.toUpperCase(),
      confidence: prediction.score,
      isCorrect: isCorrect,
      inferenceMs: prediction.inferenceMs,
      platform: kIsWeb ? 'web' : 'android',
      createdAt: DateTime.now(),
    );

    _sessionAttempts++;
    if (isCorrect) {
      _sessionCorrect++;
    }

    if (supabase == null) {
      final fallbackXp = isCorrect ? (target != null ? 15 : 10) : 2;
      _sessionXpEarned += fallbackXp;
      if (isCorrect && isTargetPractice) {
        _triggerCelebration(big: false);
      }
      notifyListeners();
      return null;
    }

    try {
      final result = await supabase.recordPracticeAttempt(attempt);
      if (_disposed) return result;

      final isRemoteSession =
          supabase.isRemoteConfigured &&
          !(supabase.currentSession?.isLocalDemo ?? true);
      if (!result.syncedToRemote && isRemoteSession) {
        _syncService?.enqueueAttempt(attempt);
      }

      _lastSubmissionResult = result;
      _sessionXpEarned += result.totalXpGained;

      final isMajorMilestone =
          result.leveledUp ||
          result.completedQuests.isNotEmpty ||
          result.earnedBadges.isNotEmpty;
      if (isMajorMilestone || (isCorrect && isTargetPractice)) {
        _triggerCelebration(big: isMajorMilestone);
      }

      onAttemptRecorded?.call();
      notifyListeners();
      return result;
    } catch (_) {
      _syncService?.enqueueAttempt(attempt);
      notifyListeners();
      return null;
    }
  }

  void _triggerCelebration({required bool big}) {
    _lastCelebrationIsBig = big;
    _celebrationNonce++;
  }

  Future<void> pauseForBackground() async {
    if (_disposed || _status != PracticeStatus.ready) return;
    _pausedByLifecycle = true;
    final sub = _frameSubscription;
    _frameSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    try {
      await _tracking.stop();
    } catch (_) {}
    _set(PracticeStatus.idle, 'Kamera dijeda saat aplikasi di latar belakang.');
  }

  Future<void> resumeFromBackground() async {
    if (_disposed || !_pausedByLifecycle) return;
    _pausedByLifecycle = false;
    await initialize();
  }

  Future<void> stopSession() async {
    if (_disposed) return;
    _pausedByLifecycle = false;
    final sub = _frameSubscription;
    _frameSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    try {
      await _tracking.stop();
    } catch (_) {}
    _smoother.clear();
    _latestFrame = null;
    _latestPrediction = null;
    _lastFrameAt = null;
    _currentFps = 0.0;
    _set(
      PracticeStatus.idle,
      'Kamera dihentikan. Tekan Mulai untuk berlatih kembali.',
    );
  }

  void _set(PracticeStatus status, [String? message]) {
    if (_disposed) return;
    _status = status;
    _message = message;
    notifyListeners();
  }

  Future<void> _stopAndDispose() async {
    await _frameSubscription?.cancel();
    _frameSubscription = null;
    try {
      await _tracking.stop();
    } catch (e, st) {
      debugPrint('PracticeController.stop unexpected error: $e\n$st');
    }
    try {
      await _tracking.dispose();
    } catch (e, st) {
      debugPrint('PracticeController.dispose unexpected error: $e\n$st');
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    // Pastikan kamera/tracker dilepas saat layar practice ditutup.
    unawaited(_stopAndDispose());
    super.dispose();
  }
}
