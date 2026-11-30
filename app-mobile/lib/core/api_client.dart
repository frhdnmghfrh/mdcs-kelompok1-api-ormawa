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

class ApiClient {
  ApiClient({
    required String baseUrl,
    required this.tokenProvider,
    this.onUnauthorized,
  }) : _dio = Dio(
          BaseOptions(
            baseUrl: ApiConfig.normalizeBaseUrl(baseUrl),
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 15),
            sendTimeout: const Duration(seconds: 15),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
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
          if (statusCode == 401 && !isLoginCall) {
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
          'Koneksi ke server API timeout. Pastikan server menyala dan Base URL sudah benar.',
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

    if (rawErrors is Map) {
      rawErrors.forEach((key, value) {
        final keyStr = key.toString();
        if (keyStr == 'version_sekarang') {
          currentVersion = parseNullableInt(value);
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
    );
  }
}
