import 'package:dio/dio.dart' show FormData, MultipartFile;

import '../core/api_client.dart';
import '../core/json_helpers.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/user.dart';
import '../models/worker_dashboard.dart';

class LoginResult {
  const LoginResult({required this.token, required this.user});

  final String token;
  final User user;
}

/// Hasil permintaan kode ganti email.
class EmailChangeRequest {
  const EmailChangeRequest({required this.email, required this.resendIn});

  /// Alamat tujuan kode (sudah dinormalkan server, huruf kecil).
  final String email;

  /// Detik yang harus ditunggu sebelum kode boleh diminta ulang.
  final int resendIn;
}

/// Hasil permintaan kode lupa kata sandi.
class PasswordCodeRequest {
  const PasswordCodeRequest({required this.email, required this.resendIn});

  final String email;
  final int resendIn;
}

/// Semua endpoint API Terop dalam satu tempat, dengan tipe data yang jelas.
class TeropApi {
  TeropApi(this._c);

  final ApiClient _c;

  Map<String, dynamic> _obj(dynamic json) => asMap(asMap(json)['data']);
  List<Map<String, dynamic>> _list(dynamic json) =>
      asMapList(asMap(json)['data']);

  // ---- Akun ----

  Future<LoginResult> login(
    String email,
    String password,
    String deviceName,
  ) async {
    final d = _obj(
      await _c.post('/login', {
        'email': email,
        'password': password,
        'device_name': deviceName,
      }),
    );
    return LoginResult(
      token: asString(d['token']),
      user: User.fromJson(asMap(d['user'])),
    );
  }

  Future<void> logout() async {
    await _c.post('/logout');
  }

  /// Hapus akun sendiri secara permanen.
  Future<void> deleteAccount({
    required String password,
    required String confirmation,
  }) async {
    await _c.delete('/me', {
      'password': password,
      'confirmation': confirmation,
    });
  }

  Future<User> me() async => User.fromJson(_obj(await _c.get('/me')));

  /// Ubah nama dan "tentang saya". Email tidak bisa diubah di sini: pakai [requestEmailChange].
  Future<User> updateProfile({
    required String name,
    String? about,
  }) async => User.fromJson(
    _obj(await _c.patch('/me', {'name': name, 'about': ?about})),
  );

  /// Kirim kode verifikasi ke [email] baru (lewat SMTP di server).
  /// Email akun belum berubah sampai [verifyEmailChange] berhasil.
  Future<EmailChangeRequest> requestEmailChange({
    required String email,
    required String currentPassword,
  }) async {
    final d = _obj(
      await _c.post('/me/email/request', {
        'email': email,
        'current_password': currentPassword,
      }),
    );
    return EmailChangeRequest(
      email: asString(d['email'], email),
      resendIn: asInt(d['resend_in'], 60),
    );
  }

  /// Masukkan kode 6 angka dari email baru; bila benar, email akun diganti.
  Future<User> verifyEmailChange(String code) async =>
      User.fromJson(_obj(await _c.post('/me/email/verify', {'code': code})));

  /// Pastikan kata sandi saat ini benar sebelum meminta kata sandi baru.
  Future<void> checkPassword(String current) async {
    await _c.post('/me/password/check', {'current_password': current});
  }

  /// Lupa kata sandi: kirim kode 6 angka ke email akun.
  Future<PasswordCodeRequest> requestPasswordCode() async {
    final d = _obj(await _c.post('/me/password/code'));
    return PasswordCodeRequest(
      email: asString(d['email']),
      resendIn: asInt(d['resend_in'], 60),
    );
  }

  /// Cek kode dari email sebelum meminta kata sandi baru.
  Future<void> verifyPasswordCode(String code) async {
    await _c.post('/me/password/code/verify', {'code': code});
  }

  /// Ganti kata sandi memakai kode dari email (tanpa kata sandi lama).
  Future<void> resetPassword({
    required String code,
    required String password,
    required String confirmation,
  }) async {
    await _c.put('/me/password/reset', {
      'code': code,
      'password': password,
      'password_confirmation': confirmation,
    });
  }

  Future<void> updatePassword({
    required String current,
    required String password,
    required String confirmation,
  }) async {
    await _c.put('/me/password', {
      'current_password': current,
      'password': password,
      'password_confirmation': confirmation,
    });
  }

  /// Unggah foto profil (JPG/PNG/WebP, maks. 2 MB) sebagai multipart.
  Future<User> uploadAvatar(
    List<int> bytes, {
    String filename = 'avatar.jpg',
  }) async {
    final form = FormData.fromMap({
      'avatar': MultipartFile.fromBytes(bytes, filename: filename),
    });
    return User.fromJson(_obj(await _c.post('/me/avatar', form)));
  }

  Future<User> deleteAvatar() async =>
      User.fromJson(_obj(await _c.delete('/me/avatar')));

  // ---- Produk (admin) ----

  Future<List<Product>> products() async =>
      _list(await _c.get('/products')).map(Product.fromJson).toList();

  Future<Product> createProduct(Product p) async =>
      Product.fromJson(_obj(await _c.post('/products', p.toJson())));

  Future<Product> updateProduct(Product p) async =>
      Product.fromJson(_obj(await _c.put('/products/${p.id}', p.toJson())));

  Future<void> deleteProduct(int id) async {
    await _c.delete('/products/$id');
  }

  // ---- Pesanan (admin) ----

  Future<List<Order>> orders() async =>
      _list(await _c.get('/orders')).map(Order.fromJson).toList();

  Future<Order> order(int id) async =>
      Order.fromJson(_obj(await _c.get('/orders/$id')));

  Future<Order> createOrder(OrderDraft draft) async =>
      Order.fromJson(_obj(await _c.post('/orders', draft.toJson())));

  Future<Order> updateOrder(int id, OrderDraft draft) async =>
      Order.fromJson(_obj(await _c.put('/orders/$id', draft.toJson())));

  Future<void> updateStatusPembayaran(int id, String status) async {
    await _c.patch('/orders/$id/status', {'status_pembayaran': status});
  }

  Future<void> deleteOrder(int id) async {
    await _c.delete('/orders/$id');
  }

  Future<Order> savePekerja(int orderId, List<PekerjaTugas> pekerja) async =>
      Order.fromJson(
        _obj(
          await _c.put('/orders/$orderId/pekerja', {
            'pekerja': pekerja.map((p) => p.toJson()).toList(),
          }),
        ),
      );

  // ---- Pekerja (admin) ----

  Future<List<User>> workers() async =>
      _list(await _c.get('/users')).map(User.fromJson).toList();

  Future<User> createUser({
    required String name,
    required String email,
    required String role,
    required String password,
    required String confirmation,
  }) async => User.fromJson(
    _obj(
      await _c.post('/users', {
        'name': name,
        'email': email,
        'role': role,
        'password': password,
        'password_confirmation': confirmation,
      }),
    ),
  );

  Future<void> deleteUser(int id) async {
    await _c.delete('/users/$id');
  }

  // ---- Dashboard pekerja ----

  Future<WorkerDashboard> workerDashboard() async =>
      WorkerDashboard.fromJson(_obj(await _c.get('/pekerja/dashboard')));
}