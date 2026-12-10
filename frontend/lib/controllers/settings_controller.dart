import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Controller preferensi lokal (kamera, overlay landmark, aksesibilitas)
/// yang disimpan secara persisten menggunakan `shared_preferences`.
class SettingsController extends ChangeNotifier {
  static const String _keyMirrorCamera = 'isyaratify_mirror_camera_preview';
  static const String _keyShowOverlay = 'isyaratify_show_landmark_overlay';
  static const String _keyShowFeedbackBanner =
      'isyaratify_show_text_feedback_banner';

  bool _mirrorCameraPreview = true;
  bool _showLandmarkOverlay = true;
  bool _showTextFeedbackBanner = true;
  bool _loaded = false;

  bool get mirrorCameraPreview => _mirrorCameraPreview;
  bool get showLandmarkOverlay => _showLandmarkOverlay;
  bool get showTextFeedbackBanner => _showTextFeedbackBanner;
  bool get isLoaded => _loaded;

  Future<void> load() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance().timeout(
        const Duration(milliseconds: 600),
      );
      _mirrorCameraPreview = prefs.getBool(_keyMirrorCamera) ?? true;
      _showLandmarkOverlay = prefs.getBool(_keyShowOverlay) ?? true;
      _showTextFeedbackBanner = prefs.getBool(_keyShowFeedbackBanner) ?? true;
    } catch (_) {
      // Tetap gunakan nilai default aman bila plugin belum tersedia pada test.
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  void setMirrorCameraPreview(bool value) {
    if (_mirrorCameraPreview == value) return;
    _mirrorCameraPreview = value;
    notifyListeners();
    unawaited(_persistBool(_keyMirrorCamera, value));
  }

  void setShowLandmarkOverlay(bool value) {
    if (_showLandmarkOverlay == value) return;
    _showLandmarkOverlay = value;
    notifyListeners();
    unawaited(_persistBool(_keyShowOverlay, value));
  }

  void setShowTextFeedbackBanner(bool value) {
    if (_showTextFeedbackBanner == value) return;
    _showTextFeedbackBanner = value;
    notifyListeners();
    unawaited(_persistBool(_keyShowFeedbackBanner, value));
  }

  Future<void> _persistBool(String key, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (_) {
      // Abaikan kegagalan penyimpanan ringan pada lingkungan uji.
    }
  }
}
