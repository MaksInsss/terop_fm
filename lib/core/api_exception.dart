import 'dart:convert';

/// Error dari API atau jaringan, dengan pesan yang siap ditampilkan ke pengguna.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.errors = const {}});

  /// Tidak bisa menghubungi server (offline, timeout, server mati).
  factory ApiException.network([String? detail]) => ApiException(
    'Tidak dapat terhubung ke server. Periksa koneksi internet Anda lalu coba lagi.'
    '${detail == null ? '' : '\n($detail)'}',
  );

  /// Membuat error dari respons HTTP non-2xx milik Laravel:
  /// `{"message": "...", "errors": {"field": ["pesan"]}}`.
  factory ApiException.fromResponse(int status, String body) {
    String? message;
    var errors = <String, List<String>>{};

    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        message = decoded['message']?.toString();
        final raw = decoded['errors'];
        if (raw is Map) {
          errors = {
            for (final e in raw.entries)
              e.key.toString(): e.value is List
                  ? (e.value as List).map((x) => x.toString()).toList()
                  : [e.value.toString()],
          };
        }
      }
    } catch (_) {
      // Bukan JSON (misalnya halaman error HTML dari server) - pakai pesan bawaan.
    }

    message ??= switch (status) {
      401 => 'Sesi berakhir. Silakan login kembali.',
      403 => 'Anda tidak punya akses ke fitur ini.',
      404 => 'Data tidak ditemukan.',
      422 => 'Data yang dikirim tidak valid.',
      429 => 'Terlalu banyak percobaan. Coba lagi sebentar lagi.',
      >= 500 => 'Terjadi kesalahan di server. Coba lagi nanti.',
      _ => 'Permintaan gagal (kode $status).',
    };

    return ApiException(message, statusCode: status, errors: errors);
  }

  final String message;
  final int? statusCode;
  final Map<String, List<String>> errors;

  bool get isUnauthorized => statusCode == 401;
  bool get isNetworkError => statusCode == null;

  /// Pesan error pertama untuk satu kolom, mis. firstError('email').
  String? firstError(String field) {
    final list = errors[field];
    return (list == null || list.isEmpty) ? null : list.first;
  }

  /// Untuk 422: pakai pesan kolom pertama (lebih spesifik dari "data tidak valid").
  String get displayMessage {
    if (errors.isNotEmpty) {
      final first = errors.values.first;
      if (first.isNotEmpty) return first.first;
    }
    return message;
  }

  @override
  String toString() => 'ApiException($statusCode): $message';
}