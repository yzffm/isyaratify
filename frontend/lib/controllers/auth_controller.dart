import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/errors/app_exceptions.dart';
import '../services/supabase_service.dart';

/// Controller autentikasi yang terhubung ke [SupabaseService] dengan
/// dukungan persistensi sesi lokal (`shared_preferences`) dan refresh JWT.
///
/// Sesuai keputusan DG-04:
/// - Seluruh fitur aplikasi mewajibkan pengguna login terlebih dahulu.
/// - Menyediakan `signInWithPassword`, `signUp`, `restoreSession`, `signOut`,
///   serta `signInPlaceholder` khusus untuk unit/widget testing.
class AuthController extends ChangeNotifier {
  AuthController({SupabaseService? supabaseService})
    : _supabaseService = supabaseService ?? SupabaseService();

  static const String _sessionStorageKey = 'isyaratify_auth_session_v1';

  final SupabaseService _supabaseService;

  bool _isAuthenticated = false;
  bool _isLoading = false;
  bool _hasRestoredSession = false;
  String? _errorMessage;

  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;
  bool get hasRestoredSession => _hasRestoredSession;
  String? get errorMessage => _errorMessage;
  AuthSession? get currentSession => _supabaseService.currentSession;
  String get displayName =>
      _supabaseService.currentSession?.displayName ?? 'Pembelajar BISINDO';
  String get userEmail => _supabaseService.currentSession?.email ?? '';

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  /// Memulihkan sesi tersimpan dari perangkat (jika pengguna mencentang
  /// "Ingat sesi") dan menyegarkan JWT Supabase bila tersedia.
  Future<void> restoreSession() async {
    if (_hasRestoredSession) return;
    _hasRestoredSession = true;
    if (_isAuthenticated) return;

    try {
      final prefs = await SharedPreferences.getInstance().timeout(
        const Duration(milliseconds: 600),
      );
      final raw = prefs.getString(_sessionStorageKey);
      if (raw == null || raw.isEmpty) return;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final saved = AuthSession.fromJson(decoded);
      if (saved.userId.isEmpty) return;

      _supabaseService.restoreSession(saved);
      if (_supabaseService.isRemoteConfigured && !saved.isLocalDemo) {
        final refreshed = await _supabaseService.refreshAccessToken();
        if (refreshed != null) {
          await _persistSession(refreshed);
        }
      }
      _isAuthenticated = true;
      notifyListeners();
    } catch (_) {
      // Abaikan bila penyimpanan lokal tidak tersedia pada lingkungan test.
    }
  }

  Future<bool> signInWithPassword({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final session = await _supabaseService.signInWithPassword(
        email: email,
        password: password,
      );
      _isAuthenticated = true;
      _isLoading = false;
      notifyListeners();
      if (rememberMe) {
        unawaited(_persistSession(session));
      } else {
        unawaited(_clearPersistedSession());
      }
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Gagal terhubung ke layanan autentikasi. Coba lagi.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> signUp({
    required String email,
    required String password,
    required String displayName,
    bool rememberMe = true,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final session = await _supabaseService.signUp(
        email: email,
        password: password,
        displayName: displayName,
      );
      _isAuthenticated = true;
      _isLoading = false;
      notifyListeners();
      if (rememberMe) {
        unawaited(_persistSession(session));
      }
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Gagal mendaftarkan akun baru. Silakan coba lagi.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Masuk cepat dengan sesi demo lokal (khusus unit/widget test).
  @visibleForTesting
  void signInPlaceholder() {
    if (_isAuthenticated) return;
    _supabaseService.signInDemo();
    _isAuthenticated = true;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> signOut() async {
    if (!_isAuthenticated) return;
    _isAuthenticated = false;
    _errorMessage = null;
    notifyListeners();
    await _clearPersistedSession();
    await _supabaseService.signOut();
  }

  Future<void> _persistSession(AuthSession session) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sessionStorageKey, jsonEncode(session.toJson()));
    } catch (_) {}
  }

  Future<void> _clearPersistedSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionStorageKey);
    } catch (_) {}
  }
}
