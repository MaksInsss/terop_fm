import 'package:flutter/foundation.dart';

class AppConfig {
  AppConfig._();

  /// Bisa diisi saat build/run:
  ///   flutter run --dart-define=API_BASE_URL=https://terop.contoh.com/api
  static const String _fromEnv = String.fromEnvironment('API_BASE_URL');

  /// Alamat API yang dipakai aplikasi. Untuk rilis, isi lewat --dart-define
  /// di atas (pengguna tidak bisa mengubahnya dari layar login).
  static String get defaultBaseUrl {
    if (_fromEnv.isNotEmpty) return _fromEnv;
    // Emulator Android memakai 10.0.2.2 untuk menjangkau komputer host.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api';
    }
    return 'http://localhost:8000/api';
  }
}