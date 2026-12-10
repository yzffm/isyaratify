import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../models/hand_landmark_model.dart';
import '../models/letter_model.dart';
import '../models/prediction_model.dart';
import 'feature_service.dart';

class MlpLayerWeights {
  const MlpLayerWeights({
    required this.weights,
    required this.biases,
    required this.activation,
  });

  final List<List<double>> weights;
  final List<double> biases;
  final String activation;

  factory MlpLayerWeights.fromJson(Map<String, dynamic> json) {
    final rawWeights = json['weights'] as List<dynamic>? ?? const <dynamic>[];
    final rawBiases = json['biases'] as List<dynamic>? ?? const <dynamic>[];
    return MlpLayerWeights(
      weights: rawWeights
          .map(
            (row) => (row as List<dynamic>)
                .map((value) => (value as num).toDouble())
                .toList(growable: false),
          )
          .toList(growable: false),
      biases: rawBiases
          .map((value) => (value as num).toDouble())
          .toList(growable: false),
      activation: (json['activation'] as String?) ?? 'relu',
    );
  }
}

class ClassifierModelMetadata {
  const ClassifierModelMetadata({
    required this.version,
    required this.labels,
    required this.inputDimension,
    required this.confidenceThreshold,
    required this.normalizeFeatures,
    required this.isPlaceholder,
    this.smoothingWindow = 7,
    this.singleHandLetters = const <String>[],
    this.twoHandLetters = const <String>[],
  });

  final String version;
  final List<String> labels;
  final int inputDimension;
  final double confidenceThreshold;
  final int smoothingWindow;
  final bool normalizeFeatures;
  final bool isPlaceholder;
  final List<String> singleHandLetters;
  final List<String> twoHandLetters;

  factory ClassifierModelMetadata.placeholder() {
    return ClassifierModelMetadata(
      version: '0.1.0-heuristic-baseline',
      labels: kDefaultBisindoLetters.map((item) => item.letter).toList(),
      inputDimension: FeatureService.mlpFeatureLength,
      confidenceThreshold: 0.55,
      smoothingWindow: 7,
      normalizeFeatures: true,
      isPlaceholder: true,
    );
  }

  factory ClassifierModelMetadata.fromJson(Map<String, dynamic> json) {
    final rawLabels = json['labels'] as List<dynamic>?;
    final rawOneHand = json['huruf_1_tangan'] as List<dynamic>?;
    final rawTwoHand = json['huruf_2_tangan'] as List<dynamic>?;
    return ClassifierModelMetadata(
      version: (json['version'] as String?) ?? '1.0.0',
      labels: rawLabels != null && rawLabels.isNotEmpty
          ? rawLabels.map((item) => item.toString().toUpperCase()).toList()
          : kDefaultBisindoLetters.map((item) => item.letter).toList(),
      inputDimension:
          (json['input_dimension'] as num?)?.toInt() ??
          FeatureService.mlpFeatureLength,
      confidenceThreshold:
          (json['confidence_threshold'] as num?)?.toDouble() ?? 0.55,
      smoothingWindow: (json['smoothing_window'] as num?)?.toInt() ?? 7,
      normalizeFeatures: (json['normalize_features'] as bool?) ?? true,
      isPlaceholder: (json['is_placeholder'] as bool?) ?? false,
      singleHandLetters: rawOneHand != null
          ? rawOneHand
                .map((item) => item.toString().toUpperCase())
                .toList(growable: false)
          : const <String>[],
      twoHandLetters: rawTwoHand != null
          ? rawTwoHand
                .map((item) => item.toString().toUpperCase())
                .toList(growable: false)
          : const <String>[],
    );
  }
}

/// Service klasifikasi gestur alfabet BISINDO secara on-device.
class ClassifierService {
  ClassifierService({FeatureService? featureService})
    : _featureService = featureService ?? const FeatureService();

  static const String defaultClassifierAssetPath = 'assets/ml/classifier.json';
  static const String defaultMetadataAssetPath =
      'assets/ml/model_metadata.json';

  static ClassifierModelMetadata? _cachedMetadata;
  static List<MlpLayerWeights>? _cachedLayers;
  static List<double>? _cachedScalerMean;
  static List<double>? _cachedScalerScale;

  final FeatureService _featureService;

  ClassifierModelMetadata _metadata = ClassifierModelMetadata.placeholder();
  List<MlpLayerWeights> _layers = const <MlpLayerWeights>[];
  List<double>? _scalerMean;
  List<double>? _scalerScale;
  bool _isInitialized = false;
  String? _loadError;
  Future<void>? _inflightInit;

  ClassifierModelMetadata get metadata => _metadata;
  bool get isInitialized => _isInitialized;
  bool get hasTrainedWeights => _layers.isNotEmpty && !_metadata.isPlaceholder;
  String? get loadError => _loadError;

  /// Memuat bobot model MLP dan metadata dari asset lokal (`assets/ml/`).
  /// Menggunakan in-memory cache untuk asset default agar perpindahan ke
  /// halaman Practice tidak mengulang parsing JSON 693 KB.
  Future<void> initialize({
    String classifierAssetPath = defaultClassifierAssetPath,
    String metadataAssetPath = defaultMetadataAssetPath,
  }) async {
    if (_isInitialized && hasTrainedWeights) return;

    final isDefaultAssets =
        classifierAssetPath == defaultClassifierAssetPath &&
        metadataAssetPath == defaultMetadataAssetPath;
    if (isDefaultAssets &&
        _cachedMetadata != null &&
        _cachedLayers != null &&
        _cachedLayers!.isNotEmpty) {
      _metadata = _cachedMetadata!;
      _layers = _cachedLayers!;
      _scalerMean = _cachedScalerMean;
      _scalerScale = _cachedScalerScale;
      _loadError = null;
      _isInitialized = true;
      return;
    }

    if (_inflightInit != null) {
      return _inflightInit!;
    }

    final future = _performInitialize(
      classifierAssetPath: classifierAssetPath,
      metadataAssetPath: metadataAssetPath,
      cacheResult: isDefaultAssets,
    );
    _inflightInit = future;
    try {
      await future;
    } finally {
      if (identical(_inflightInit, future)) {
        _inflightInit = null;
      }
    }
  }

  Future<void> _performInitialize({
    required String classifierAssetPath,
    required String metadataAssetPath,
    required bool cacheResult,
  }) async {
    _loadError = null;
    try {
      final metadataJsonStr = await rootBundle.loadString(metadataAssetPath);
      final metadataMap = jsonDecode(metadataJsonStr) as Map<String, dynamic>;
      _metadata = ClassifierModelMetadata.fromJson(metadataMap);
    } catch (e) {
      _metadata = ClassifierModelMetadata.placeholder();
      _loadError = 'Gagal memuat metadata model ($metadataAssetPath): $e';
    }

    try {
      final classifierJsonStr = await rootBundle.loadString(
        classifierAssetPath,
      );
      final classifierMap =
          jsonDecode(classifierJsonStr) as Map<String, dynamic>;
      loadFromJsonMap(classifierMap);
      if (_layers.isEmpty) {
        _loadError = 'Berkas model ($classifierAssetPath) tidak berisi bobot.';
      } else if (cacheResult && hasTrainedWeights) {
        _cachedMetadata = _metadata;
        _cachedLayers = _layers;
        _cachedScalerMean = _scalerMean;
        _cachedScalerScale = _scalerScale;
      }
    } catch (e) {
      _layers = const <MlpLayerWeights>[];
      _loadError = 'Gagal memuat model klasifikasi ($classifierAssetPath): $e';
    }

    _isInitialized = true;
  }

  /// Memuat bobot MLP langsung dari Map JSON (berguna untuk unit test parity Python-Dart).
  void loadFromJsonMap(Map<String, dynamic> json) {
    if (json.containsKey('metadata') &&
        json['metadata'] is Map<String, dynamic>) {
      _metadata = ClassifierModelMetadata.fromJson(
        json['metadata'] as Map<String, dynamic>,
      );
    }
    final rawLayers = json['layers'] as List<dynamic>? ?? const <dynamic>[];
    _layers = rawLayers
        .whereType<Map<String, dynamic>>()
        .map(MlpLayerWeights.fromJson)
        .toList(growable: false);

    final rawMean = json['scaler_mean'] as List<dynamic>?;
    final rawScale = json['scaler_scale'] as List<dynamic>?;
    _scalerMean = rawMean
        ?.map((value) => (value as num).toDouble())
        .toList(growable: false);
    _scalerScale = rawScale
        ?.map((value) => (value as num).toDouble())
        .toList(growable: false);
    _loadError = _layers.isEmpty ? 'Layer MLP kosong.' : null;
    _isInitialized = true;
  }

  /// Menjalankan inferensi pada satu frame landmark tangan.
  /// Mengembalikan `null` apabila frame belum memuat tangan valid atau bobot
  /// model belum siap.
  GesturePrediction? predictFrame(
    HandLandmarkFrame frame, {
    String? preferredTargetLetter,
  }) {
    if (_layers.isEmpty) {
      return null;
    }

    final stopwatch = Stopwatch()..start();
    final extraction = _featureService.extractFeatures(
      frame,
      normalize: _metadata.normalizeFeatures,
      targetDimension: _metadata.inputDimension,
    );

    if (!extraction.isValid) {
      stopwatch.stop();
      return null;
    }

    if (preferredTargetLetter != null &&
        RegExp(r'^[A-Z]$').hasMatch(preferredTargetLetter.toUpperCase())) {
      final upper = preferredTargetLetter.toUpperCase();
      final requiresTwoHands =
          _metadata.twoHandLetters.contains(upper) ||
          kDefaultBisindoLetters.any(
            (item) => item.letter == upper && item.requiresTwoHands,
          );
      if (requiresTwoHands && frame.handCount < 2) {
        stopwatch.stop();
        return GesturePrediction(
          letter: upper,
          score: 0.35,
          isStable: false,
          timestamp: frame.timestamp,
          inferenceMs: stopwatch.elapsedMilliseconds,
        );
      }
    }

    final probabilities = forwardPass(extraction.features);
    stopwatch.stop();
    return _predictionFromProbabilities(
      probabilities: probabilities,
      timestamp: frame.timestamp,
      inferenceMs: stopwatch.elapsedMilliseconds,
      handCount: frame.handCount,
    );
  }

  /// Menjalankan forward-pass MLP murni di Dart pada vektor fitur (126 atau 128 elemen).
  List<double> forwardPass(List<double> rawFeatures) {
    var activations = List<double>.from(rawFeatures);

    if (_scalerMean != null &&
        _scalerScale != null &&
        _scalerMean!.length == activations.length &&
        _scalerScale!.length == activations.length) {
      for (var i = 0; i < activations.length; i++) {
        final scale = _scalerScale![i].abs() > 1e-12 ? _scalerScale![i] : 1.0;
        activations[i] = (activations[i] - _scalerMean![i]) / scale;
      }
    }

    for (final layer in _layers) {
      final outDim = layer.biases.length;
      final next = List<double>.filled(outDim, 0.0);

      final isRowPerOutput =
          layer.weights.length == outDim &&
          (layer.weights.isEmpty ||
              layer.weights.first.length == activations.length);

      for (var j = 0; j < outDim; j++) {
        var sum = layer.biases[j];
        if (isRowPerOutput) {
          final row = layer.weights[j];
          for (var i = 0; i < activations.length && i < row.length; i++) {
            sum += row[i] * activations[i];
          }
        } else {
          for (
            var i = 0;
            i < activations.length && i < layer.weights.length;
            i++
          ) {
            sum += layer.weights[i][j] * activations[i];
          }
        }
        next[j] = sum;
      }

      activations = _applyActivation(next, layer.activation);
    }

    return activations;
  }

  List<double> _applyActivation(List<double> values, String activation) {
    switch (activation.toLowerCase()) {
      case 'relu':
        return values.map((v) => v > 0.0 ? v : 0.0).toList(growable: false);
      case 'tanh':
        return values.map(_tanh).toList(growable: false);
      case 'sigmoid':
      case 'logistic':
        return values
            .map((v) => 1.0 / (1.0 + math.exp(-v.clamp(-60.0, 60.0))))
            .toList(growable: false);
      case 'softmax':
        return _softmax(values);
      case 'linear':
      case 'identity':
      default:
        return values;
    }
  }

  double _tanh(double x) {
    final clamped = x.clamp(-20.0, 20.0);
    final e2x = math.exp(2.0 * clamped);
    return (e2x - 1.0) / (e2x + 1.0);
  }

  List<double> _softmax(List<double> logits) {
    if (logits.isEmpty) return const <double>[];
    final maxLogit = logits.reduce(math.max);
    final exps = logits
        .map((v) => math.exp((v - maxLogit).clamp(-60.0, 60.0)))
        .toList(growable: false);
    final sumExp = exps.fold<double>(0.0, (acc, val) => acc + val);
    if (sumExp <= 0.0) {
      return List<double>.filled(logits.length, 1.0 / logits.length);
    }
    return exps.map((v) => v / sumExp).toList(growable: false);
  }

  GesturePrediction? _predictionFromProbabilities({
    required List<double> probabilities,
    required DateTime timestamp,
    required int inferenceMs,
    int? handCount,
  }) {
    if (probabilities.isEmpty) return null;

    final normalizedProbs = _ensureNormalizedDistribution(probabilities);
    final labels = _metadata.labels;

    final Set<String>? allowedSet;
    if (handCount != null &&
        _metadata.singleHandLetters.isNotEmpty &&
        _metadata.twoHandLetters.isNotEmpty) {
      allowedSet = handCount >= 2
          ? _metadata.twoHandLetters.toSet()
          : _metadata.singleHandLetters.toSet();
    } else {
      allowedSet = null;
    }

    var bestIdx = -1;
    var bestScore = -1.0;

    for (var i = 0; i < normalizedProbs.length; i++) {
      final label = i < labels.length ? labels[i] : 'A';
      if (allowedSet != null && !allowedSet.contains(label)) {
        continue;
      }
      if (normalizedProbs[i] > bestScore) {
        bestScore = normalizedProbs[i];
        bestIdx = i;
      }
    }

    if (bestIdx < 0) {
      bestIdx = 0;
      bestScore = normalizedProbs.first;
      for (var i = 1; i < normalizedProbs.length; i++) {
        if (normalizedProbs[i] > bestScore) {
          bestScore = normalizedProbs[i];
          bestIdx = i;
        }
      }
    }

    final bestLabel = bestIdx < labels.length ? labels[bestIdx] : 'A';

    return GesturePrediction(
      letter: bestLabel,
      score: bestScore.clamp(0.0, 1.0),
      isStable: false,
      timestamp: timestamp,
      inferenceMs: inferenceMs,
    );
  }

  List<double> _ensureNormalizedDistribution(List<double> values) {
    final sum = values.fold<double>(0.0, (acc, v) => acc + v);
    final allNonNegative = values.every((v) => v >= 0.0);
    if (allNonNegative && (sum - 1.0).abs() < 1e-3) {
      return values;
    }
    return _softmax(values);
  }
}
