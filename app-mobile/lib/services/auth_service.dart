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
  static String _cachedNamaKey(String username) =>
      'ormawa_profile_nama_${username.trim().toLowerCase()}';
  static String _cachedKelasKey(String username) =>
      'ormawa_profile_kelas_${username.trim().toLowerCase()}';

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

  Future<Map<String, dynamic>> registerMahasiswa({
    required String nim,
    required String username,
    required String password,
    String? nama,
    String? kelas,
  }) async {
    final payload = <String, dynamic>{
      'nim': nim.trim(),
      'username': username.trim(),
      'password': password,
    };
    if (nama != null && nama.trim().isNotEmpty) {
      payload['nama'] = nama.trim();
    }
    if (kelas != null && kelas.trim().isNotEmpty) {
      payload['kelas'] = kelas.trim();
    }
    final res = await _apiClient.post('/auth/register', data: payload);
    final data = asJsonMap(res.data);
    final registeredNama = parseNullableString(data['nama']);
    final registeredKelas = parseNullableString(data['kelas']);
    if (registeredNama != null || registeredKelas != null) {
      await _saveCachedIdentity(
        username: username.trim(),
        nama: registeredNama,
        kelas: registeredKelas,
      );
    }
    return data;
  }

  Future<String> forgotPassword({
    required String username,
    required String nim,
    required String kelas,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final res = await _apiClient.post(
      '/auth/forgot-password',
      data: {
        'username': username.trim(),
        'nim': nim.trim(),
        'kelas': kelas.trim(),
        'new_password': newPassword,
        'new_password_confirmation': confirmPassword,
      },
    );
    return res.message;
  }

  Future<void> cacheStudentIdentity({
    String? nama,
    String? kelas,
  }) async {
    final current = _user;
    if (current == null) return;
    final cleanNama = parseNullableString(nama);
    final cleanKelas = parseNullableString(kelas);
    if (cleanNama == null && cleanKelas == null) return;

    await _saveCachedIdentity(
      username: current.username,
      nama: cleanNama,
      kelas: cleanKelas,
    );
    _user = current.copyWith(
      nama: cleanNama ?? current.nama,
      kelas: cleanKelas ?? current.kelas,
    );
    notifyListeners();
  }

  Future<void> _saveCachedIdentity({
    required String username,
    String? nama,
    String? kelas,
  }) async {
    _prefs ??= await SharedPreferences.getInstance();
    if (nama != null && nama.isNotEmpty) {
      await _prefs?.setString(_cachedNamaKey(username), nama);
    }
    if (kelas != null && kelas.isNotEmpty) {
      await _prefs?.setString(_cachedKelasKey(username), kelas);
    }
  }

  Future<UserProfile> refreshProfile() async {
    final res = await _apiClient.get('/me');
    var profile = UserProfile.fromJson(asJsonMap(res.data));
    _prefs ??= await SharedPreferences.getInstance();

    if (profile.nama != null || profile.kelas != null) {
      await _saveCachedIdentity(
        username: profile.username,
        nama: profile.nama,
        kelas: profile.kelas,
      );
    } else {
      final cachedNama = _prefs?.getString(_cachedNamaKey(profile.username));
      final cachedKelas = _prefs?.getString(_cachedKelasKey(profile.username));
      if (cachedNama != null || cachedKelas != null) {
        profile = profile.copyWith(nama: cachedNama, kelas: cachedKelas);
      }
    }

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
