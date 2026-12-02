import 'dart:convert';

import 'package:dio/dio.dart';

import 'api_config.dart';
import 'api_exception.dart';
import 'json_helpers.dart';

class ApiEnvelope {
  const ApiEnvelope({
    required this.status,
    required this.message,
    required this.data,
    this.meta,
  });

  final String status;
  final String message;
  final dynamic data;
  final Map<String, dynamic>? meta;
}

class RawApiResult {
  const RawApiResult({
    required this.statusCode,
    required this.elapsedMs,
    required this.bodyText,
    required this.requestUrl,
  });

  final int? statusCode;
  final int elapsedMs;
  final String bodyText;
  final String requestUrl;
}

class ApiClient {
  ApiClient({
    required String baseUrl,
    required this.tokenProvider,
    this.onUnauthorized,
  }) : _dio = Dio(
          BaseOptions(
            baseUrl: ApiConfig.normalizeBaseUrl(baseUrl),
            // 75s timeout to comfortably support Render free-tier cold start (~50s)
            connectTimeout: const Duration(seconds: 75),
            receiveTimeout: const Duration(seconds: 75),
            sendTimeout: const Duration(seconds: 75),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'X-Client-Type': 'mobile',
            },
          ),
        ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = tokenProvider();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          final statusCode = error.response?.statusCode;
          final isLoginCall = error.requestOptions.path.contains('/auth/login');
          final isSwaggerProbe =
              error.requestOptions.extra['skipAuthLogout'] == true;
          if (statusCode == 401 && !isLoginCall && !isSwaggerProbe) {
            onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio _dio;
  final String? Function() tokenProvider;
  final void Function()? onUnauthorized;

  String get baseUrl => _dio.options.baseUrl;

  void updateBaseUrl(String newBaseUrl) {
    _dio.options.baseUrl = ApiConfig.normalizeBaseUrl(newBaseUrl);
  }

  Future<ApiEnvelope> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    return _request(
      () => _dio.get<dynamic>(
        path,
        queryParameters: _cleanQuery(queryParameters),
      ),
    );
  }

  Future<ApiEnvelope> post(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    return _request(() => _dio.post<dynamic>(path, data: data));
  }

  Future<ApiEnvelope> put(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    return _request(() => _dio.put<dynamic>(path, data: data));
  }

  Future<ApiEnvelope> delete(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    return _request(
      () => _dio.delete<dynamic>(
        path,
        queryParameters: _cleanQuery(queryParameters),
      ),
    );
  }

  /// Executes an arbitrary request for the in-app Swagger API Explorer without logging out on 401.
  Future<RawApiResult> executeRaw({
    required String method,
    required String path,
    bool useRootUrl = false,
    dynamic data,
  }) async {
    final watch = Stopwatch()..start();
    final targetUrl = useRootUrl
        ? '${ApiConfig.rootUrlFrom(_dio.options.baseUrl)}$path'
        : '${_dio.options.baseUrl}$path';

    try {
      final response = await _dio.request<dynamic>(
        targetUrl,
        data: data,
        options: Options(
          method: method.toUpperCase(),
          validateStatus: (_) => true,
          extra: const {'skipAuthLogout': true},
        ),
      );
      watch.stop();
      return RawApiResult(
        statusCode: response.statusCode,
        elapsedMs: watch.elapsedMilliseconds,
        bodyText: _prettyBody(response.data),
        requestUrl: targetUrl,
      );
    } on DioException catch (e) {
      watch.stop();
      final mapped = _mapDioError(e);
      return RawApiResult(
        statusCode: e.response?.statusCode,
        elapsedMs: watch.elapsedMilliseconds,
        bodyText: e.response != null
            ? _prettyBody(e.response!.data)
            : mapped.message,
        requestUrl: targetUrl,
      );
    }
  }

  String _prettyBody(dynamic raw) {
    if (raw == null) return '(empty body)';
    if (raw is Map || raw is List) {
      return const JsonEncoder.withIndent('  ').convert(raw);
    }
    final text = raw.toString();
    if (text.trim().isEmpty) return '(empty body)';
    try {
      final decoded = jsonDecode(text);
      return const JsonEncoder.withIndent('  ').convert(decoded);
    } catch (_) {
      return text;
    }
  }

  Map<String, dynamic>? _cleanQuery(Map<String, dynamic>? raw) {
    if (raw == null) return null;
    final cleaned = <String, dynamic>{};
    raw.forEach((key, value) {
      if (value == null) return;
      if (value is String && value.trim().isEmpty) return;
      cleaned[key] = value;
    });
    return cleaned.isEmpty ? null : cleaned;
  }

  Future<ApiEnvelope> _request(Future<Response<dynamic>> Function() call) async {
    try {
      final response = await call();
      final body = asJsonMap(response.data);
      if (body.isEmpty) {
        return ApiEnvelope(
          status: 'success',
          message: 'Berhasil',
          data: response.data,
        );
      }
      final rawMeta = body['meta'];
      return ApiEnvelope(
        status: parseString(body['status'], fallback: 'success'),
        message: parseString(body['message'], fallback: 'Berhasil'),
        data: body['data'],
        meta: rawMeta is Map ? asJsonMap(rawMeta) : null,
      );
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  ApiException _mapDioError(DioException error) {
    final response = error.response;
    if (response == null) {
      final message = switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout =>
          'Koneksi ke server API timeout. Jika memakai Render gratis, server mungkin baru bangun (~50 dtk) — coba sekali lagi.',
        DioExceptionType.connectionError =>
          'Tidak dapat terhubung ke server API (${_dio.options.baseUrl}). Periksa WiFi/IP server.',
        _ => 'Gagal terhubung ke server API. Periksa koneksi jaringan Anda.',
      };
      return ApiException(message: message, isNetworkError: true);
    }

    final statusCode = response.statusCode;
    final body = asJsonMap(response.data);
    final rawErrors = body['errors'];
    final fieldErrors = <String, String>{};
    int? currentVersion;
    int? activeUkmId;
    String? activeUkmName;

    if (rawErrors is Map) {
      rawErrors.forEach((key, value) {
        final keyStr = key.toString();
        if (keyStr == 'version_sekarang') {
          currentVersion = parseNullableInt(value);
        } else if (keyStr == 'id_ukm_aktif') {
          activeUkmId = parseNullableInt(value);
        } else if (keyStr == 'nama_ukm_aktif') {
          activeUkmName = parseNullableString(value);
        } else if (value != null) {
          fieldErrors[keyStr] = value.toString();
        }
      });
    }

    final defaultMessage = switch (statusCode) {
      401 => 'Sesi tidak valid atau sudah berakhir. Silakan login ulang.',
      403 => 'Anda tidak memiliki hak akses untuk melakukan aksi ini.',
      404 => 'Data tidak ditemukan.',
      409 =>
        'Konflik data: data sudah diubah pengguna lain atau masih dipakai relasi lain. Muat ulang lalu coba lagi.',
      422 => 'Input tidak valid. Periksa kembali isian formulir.',
      429 => 'Terlalu banyak permintaan. Tunggu sebentar lalu coba lagi.',
      _ => 'Terjadi kesalahan pada server (HTTP $statusCode).',
    };

    final message = parseNullableString(body['message']) ?? defaultMessage;

    return ApiException(
      message: message,
      statusCode: statusCode,
      fieldErrors: fieldErrors,
      currentVersion: currentVersion,
      activeUkmId: activeUkmId,
      activeUkmName: activeUkmName,
    );
  }
}
