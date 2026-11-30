import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';
import '../core/api_config.dart';
import '../core/api_exception.dart';
import '../core/json_helpers.dart';
import '../models/user_session.dart';

class AuthService extends ChangeNotifier {
  AuthService({SharedPreferences? storage}) : _prefs = storage {
    _apiClient = ApiClient(
      baseUrl: _baseUrl,
      tokenProvider: () => _token,
      onUnauthorized: _handleUnauthorized,
    );
  }

  static const _tokenKey = 'ormawa_jwt_token';
  static const _baseUrlKey = 'ormawa_api_base_url';

  SharedPreferences? _prefs;
  late final ApiClient _apiClient;

  String _baseUrl = ApiConfig.defaultBaseUrl;
  String? _token;
  UserProfile? _user;
  bool _initialized = false;
  bool _isBusy = false;
  String? _sessionNotice;

  ApiClient get apiClient => _apiClient;
  String get baseUrl => _baseUrl;
  String? get token => _token;
  UserProfile? get user => _user;
  bool get isInitialized => _initialized;
  bool get isAuthenticated => _token != null && _user != null;
  bool get isBusy => _isBusy;
  String? get sessionNotice => _sessionNotice;

  Future<void> initialize() async {
    _prefs ??= await SharedPreferences.getInstance();
    final savedUrl = _prefs?.getString(_baseUrlKey);
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      _baseUrl = ApiConfig.normalizeBaseUrl(savedUrl);
      _apiClient.updateBaseUrl(_baseUrl);
    }

    final savedToken = _prefs?.getString(_tokenKey);
    if (savedToken != null && savedToken.isNotEmpty) {
      _token = savedToken;
      try {
        await refreshProfile();
      } on ApiException catch (e) {
        if (e.isUnauthorized) {
          await _clearSession(
            notice: 'Sesi sebelumnya telah berakhir. Silakan login kembali.',
          );
        } else {
          // Keep user at login screen if server cannot be reached during startup
          await _clearSession(
            notice: 'Tidak dapat memverifikasi sesi ke server. Silakan cek koneksi dan login.',
          );
        }
      } catch (_) {
        await _clearSession();
      }
    }

    _initialized = true;
    notifyListeners();
  }

  Future<void> updateBaseUrl(String rawUrl) async {
    _prefs ??= await SharedPreferences.getInstance();
    final normalized = ApiConfig.normalizeBaseUrl(rawUrl);
    _baseUrl = normalized;
    _apiClient.updateBaseUrl(normalized);
    await _prefs?.setString(_baseUrlKey, normalized);
    notifyListeners();
  }

  void clearSessionNotice() {
    if (_sessionNotice != null) {
      _sessionNotice = null;
      notifyListeners();
    }
  }

  Future<void> login({
    required String username,
    required String password,
  }) async {
    _isBusy = true;
    _sessionNotice = null;
    notifyListeners();

    try {
      final res = await _apiClient.post(
        '/auth/login',
        data: {
          'username': username.trim(),
          'password': password,
        },
      );
      final data = asJsonMap(res.data);
      final token = parseNullableString(data['token']);
      if (token == null || token.isEmpty) {
        throw const ApiException(
          message: 'Response login tidak mengandung token JWT.',
        );
      }

      _token = token;
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs?.setString(_tokenKey, token);

      await refreshProfile();
    } catch (e) {
      await _clearSession(notify: false);
      rethrow;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<UserProfile> refreshProfile() async {
    final res = await _apiClient.get('/me');
    final profile = UserProfile.fromJson(asJsonMap(res.data));
    _user = profile;
    notifyListeners();
    return profile;
  }

  Future<void> logout() async {
    await _clearSession(notice: 'Anda telah keluar dari akun.');
  }

  void _handleUnauthorized() {
    if (_token == null && _user == null) return;
    _clearSession(
      notice: 'Sesi berakhir atau token tidak valid (401). Silakan login ulang.',
    );
  }

  Future<void> _clearSession({String? notice, bool notify = true}) async {
    _token = null;
    _user = null;
    _sessionNotice = notice;
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.remove(_tokenKey);
    if (notify) {
      notifyListeners();
    }
  }
}
