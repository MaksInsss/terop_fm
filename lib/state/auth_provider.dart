import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../models/user.dart';
import '../services/terop_api.dart';

enum AuthStatus {
  /// Sedang memeriksa sesi tersimpan (atau gagal memeriksanya: lihat [startupError]).
  unknown,
  loggedOut,
  loggedIn,
}

class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required this.client,
    required this.api,
    required this._prefs,
  }) {
    client.onUnauthorized = _handleUnauthorized;
  }

  final ApiClient client;
  final TeropApi api;
  final SharedPreferences _prefs;

  static const _kToken = 'auth_token';
  static const _kServer = 'server_url';

  AuthStatus status = AuthStatus.unknown;
  User? user;

  /// Pesan bila pemeriksaan sesi awal gagal karena jaringan (tampilkan tombol "Coba lagi").
  String? startupError;

  /// Dipanggil saat sesi berakhir agar UI kembali ke layar paling awal.
  void Function()? onSessionEnded;

  String get serverUrl => client.baseUrl;

  /// Memulihkan sesi dari penyimpanan. Dipanggil sekali saat aplikasi mulai.
  Future<void> init() async {
    startupError = null;
    // Alamat server tidak bisa diubah pengguna lagi; buang sisa alamat lama
    // agar tidak menimpa AppConfig.defaultBaseUrl.
    await _prefs.remove(_kServer);

    final token = _prefs.getString(_kToken);
    if (token == null || token.isEmpty) {
      status = AuthStatus.loggedOut;
      notifyListeners();
      return;
    }

    client.token = token;
    try {
      user = await api.me();
      status = AuthStatus.loggedIn;
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await _clearSession();
        status = AuthStatus.loggedOut;
      } else {
        status = AuthStatus.unknown;
        startupError = e.displayMessage;
      }
    }
    notifyListeners();
  }

  /// Melempar [ApiException] bila gagal (kata sandi salah, server tidak terjangkau, dst).
  ///
  /// [remember] false = sesi tidak disimpan; pengguna harus login lagi setelah
  /// aplikasi ditutup.
  Future<void> login(
    String email,
    String password, {
    bool remember = true,
  }) async {
    final result = await api.login(
      email.trim().toLowerCase(),
      password,
      kIsWeb ? 'web' : defaultTargetPlatform.name,
    );

    client.token = result.token;
    if (remember) {
      await _prefs.setString(_kToken, result.token);
    } else {
      await _prefs.remove(_kToken);
    }
    user = result.user;
    status = AuthStatus.loggedIn;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await api.logout();
    } on ApiException {
      // Tetap keluar di perangkat ini walau server tidak terjangkau.
    }
    await _clearSession();
    status = AuthStatus.loggedOut;
    onSessionEnded?.call();
    notifyListeners();
  }

  /// Akun sudah dihapus di server: cukup bersihkan sesi di perangkat ini.
  Future<void> accountDeleted() async {
    await _clearSession();
    status = AuthStatus.loggedOut;
    onSessionEnded?.call();
    notifyListeners();
  }

  void updateUser(User updated) {
    user = updated;
    notifyListeners();
  }

  Future<void> _clearSession() async {
    client.token = null;
    user = null;
    await _prefs.remove(_kToken);
  }

  void _handleUnauthorized() {
    if (status != AuthStatus.loggedIn) return;
    _clearSession().then((_) {
      status = AuthStatus.loggedOut;
      onSessionEnded?.call();
      notifyListeners();
    });
  }
}