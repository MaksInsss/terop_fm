import 'dart:convert';

import 'package:dio/dio.dart';

import 'api_exception.dart';

/// Klien API berbasis Dio: menambah header & token, mengurai JSON, dan
/// menerjemahkan semua kegagalan menjadi [ApiException] yang siap ditampilkan.
class ApiClient {
  ApiClient({required String baseUrl, Dio? dio}) : _dio = dio ?? Dio() {
    _dio.options
      ..baseUrl = baseUrl
      ..connectTimeout = const Duration(seconds: 15)
      ..sendTimeout = const Duration(seconds: 20)
      ..receiveTimeout = const Duration(seconds: 20)
      // Isi respons dibaca sebagai teks lalu diurai sendiri, supaya balasan
      // non-JSON (mis. halaman error HTML) bisa ditangani dengan pesan jelas.
      ..responseType = ResponseType.plain
      ..headers['Accept'] = 'application/json';

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final t = token;
          if (t != null) options.headers['Authorization'] = 'Bearer $t';
          handler.next(options);
        },
      ),
    );
  }

  final Dio _dio;

  /// Mis. "http://10.0.2.2:8000/api" (tanpa garis miring di akhir).
  String get baseUrl => _dio.options.baseUrl;
  set baseUrl(String value) => _dio.options.baseUrl = value;

  /// Token Bearer milik user yang sedang login.
  String? token;

  /// Dipanggil sekali saat server menjawab 401 (sesi habis/dicabut).
  void Function()? onUnauthorized;

  Future<dynamic> get(String path) => _send('GET', path);
  Future<dynamic> post(String path, [Object? body]) =>
      _send('POST', path, body);
  Future<dynamic> put(String path, [Object? body]) => _send('PUT', path, body);
  Future<dynamic> patch(String path, [Object? body]) =>
      _send('PATCH', path, body);
  Future<dynamic> delete(String path, [Object? body]) =>
      _send('DELETE', path, body);

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    final Response<String> res;
    try {
      res = await _dio.request<String>(
        path,
        data: body,
        options: Options(method: method),
      );
    } on DioException catch (e) {
      throw _toApiException(e);
    } catch (_) {
      // Alamat tidak valid, dsb.
      throw ApiException.network();
    }

    final text = res.data ?? '';
    if (text.trim().isEmpty) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      throw ApiException(
        'Respons server tidak dikenali. Coba lagi nanti atau hubungi admin.',
        statusCode: res.statusCode,
      );
    }
  }

  ApiException _toApiException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiException.network('waktu habis');
      case DioExceptionType.badCertificate:
        return ApiException.network('sertifikat server tidak valid');
      case DioExceptionType.cancel:
        return ApiException('Permintaan dibatalkan.');
      case DioExceptionType.badResponse:
        final status = e.response?.statusCode ?? 0;
        final data = e.response?.data;
        final body = data is String ? data : (data == null ? '' : '$data');
        if (status == 401) onUnauthorized?.call();
        return ApiException.fromResponse(status, body);
      default:
        // connectionError, unknown, dan jenis lain yang mungkin ditambah Dio.
        return ApiException.network();
    }
  }
}