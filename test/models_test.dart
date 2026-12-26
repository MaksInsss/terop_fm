// Tes kontrak: memastikan model Dart membaca JSON ASLI dari API Laravel
// (berkas di test/fixtures dihasilkan dari server sungguhan).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:terop_app/core/api_exception.dart';
import 'package:terop_app/models/jenis_tugas.dart';
import 'package:terop_app/models/order.dart';
import 'package:terop_app/models/product.dart';
import 'package:terop_app/models/user.dart';
import 'package:terop_app/models/worker_dashboard.dart';

dynamic fixture(String name) =>
    jsonDecode(File('test/fixtures/$name.json').readAsStringSync());

void main() {
  test('login -> User', () {
    final data = fixture('login')['data'] as Map<String, dynamic>;
    final user = User.fromJson(data['user'] as Map<String, dynamic>);
    expect(user.name, equals('Super Admin'));
    expect(user.isAdmin, isTrue);
  });

  test('User membaca avatar_url (boleh null atau kosong)', () {
    Map<String, dynamic> json(Object? avatar) => {
      'id': 1,
      'name': 'Budi',
      'email': 'budi@example.com',
      'role': 'user',
      'avatar_url': avatar,
    };

    final withAvatar = User.fromJson(json('http://x/storage/avatars/a.jpg'));
    expect(withAvatar.avatarUrl, equals('http://x/storage/avatars/a.jpg'));
    expect(withAvatar.hasAvatar, isTrue);

    for (final blank in [null, '', '  ']) {
      final u = User.fromJson(json(blank));
      expect(u.avatarUrl, isNull);
      expect(u.hasAvatar, isFalse);
    }
  });

  test('daftar produk', () {
    final list = (fixture('products')['data'] as List)
        .map((e) => Product.fromJson(e as Map<String, dynamic>))
        .toList();
    expect(list.length, equals(2));
    final p = list.firstWhere((p) => p.nama == 'terop p 6x6');
    expect(p.harga, equals(300000));
    expect(p.hargaPasang, equals(3000));
    expect(p.hargaBongkar, equals(2000));
    expect(p.deskripsi, isNull);
  });

  test('Product.toJson membuang id dan mengosongkan deskripsi kosong', () {
    const p = Product(id: 9, nama: ' Kursi ', harga: 2500, deskripsi: '  ');
    final j = p.toJson();
    expect(j.containsKey('id'), isFalse);
    expect(j['nama'], equals('Kursi'));
    expect(j['deskripsi'], isNull);
    expect(j['harga_pasang'], equals(0));
  });

  test('daftar pesanan (tanpa items/pekerja)', () {
    final list = (fixture('orders_list')['data'] as List)
        .map((e) => Order.fromJson(e as Map<String, dynamic>))
        .toList();
    expect(list.length, equals(2));
    expect(list.first.items.isEmpty, isTrue);
    expect(list.first.pekerja.isEmpty, isTrue);
    expect(list.first.totalBayar, equals(1350000)); // terbaru di atas
  });

  test('detail pesanan lama dari database pengguna', () {
    final o = Order.fromJson(
      fixture('order_detail')['data'] as Map<String, dynamic>,
    );
    expect(o.nomorNota, equals('INV-1782878112'));
    expect(o.namaPemesan, equals('aku'));
    expect(o.tanggalDibutuhkan!.day, equals(12));
    expect(o.tanggalDibutuhkan!.month, equals(2));
    expect(o.catatan, isNull);
    expect(o.items.length, equals(1));
    expect(o.items.first.namaProduk, equals('terop p 6x6'));
    expect(o.items.first.subtotal, equals(300000));
    expect(o.upahPerTugas[JenisTugas.pasang], equals(3000));
    expect(o.upahPerTugas[JenisTugas.bongkarPasang], equals(5000));
    expect(o.upahPerTugas.containsKey(JenisTugas.tidakIkut), isFalse);
  });

  test('pesanan dengan pembagian pekerja', () {
    final o = Order.fromJson(
      fixture('order_with_pekerja')['data'] as Map<String, dynamic>,
    );
    expect(o.totalBayar, equals(1350000));
    expect(o.catatan, equals('warna putih'));
    expect(o.pekerja.length, equals(2));
    final aku = o.pekerja.firstWhere((p) => p.name == 'aku');
    expect(aku.jenisTugas, equals(JenisTugas.pasang));
    expect(aku.upah, equals(14000));
    expect(aku.selesai, isFalse);
    expect(aku.ikut, isTrue);
  });

  test('PekerjaTugas.toJson: tidak ikut tidak pernah selesai', () {
    const p = PekerjaTugas(
      userId: 7,
      name: 'Budi',
      jenisTugas: JenisTugas.tidakIkut,
      upah: 0,
      selesai: true,
    );
    expect(p.toJson()['selesai'], isFalse);
    final q = p.copyWith(jenisTugas: JenisTugas.bongkar);
    expect(q.toJson()['jenis_tugas'], equals('bongkar'));
    expect(q.toJson()['selesai'], isTrue);
    expect(q.toJson()['user_id'], equals(7));
  });

  test('OrderDraft.toJson memakai format API', () {
    final d = OrderDraft(
      namaPemesan: ' Pak Joko ',
      tanggalDibutuhkan: DateTime(2027, 2, 1),
      alamat: ' Ponorogo ',
      statusPembayaran: 'Lunas',
      catatan: '   ',
      items: const [OrderItemDraft(productId: 1, jumlah: 3)],
    );
    final j = d.toJson();
    expect(j['nama_pemesan'], equals('Pak Joko'));
    expect(j['tanggal_dibutuhkan'], equals('2027-02-01'));
    expect(j['alamat'], equals('Ponorogo'));
    expect(j['catatan'], isNull);
    expect((j['items'] as List).first['jumlah'], equals(3));
    // status harus salah satu nilai yang diterima server
    expect(statusPembayaranList.contains(j['status_pembayaran']), isTrue);
  });

  test('dashboard pekerja', () {
    final d = WorkerDashboard.fromJson(
      fixture('worker_dashboard')['data'] as Map<String, dynamic>,
    );
    expect(d.totalGaji, equals(5000));
    expect(d.pekerjaanSelesai, equals(1));
    expect(d.pekerjaanAktif, equals(1));
    expect(d.tugasAktif.length, equals(1));
    expect(d.tugasAktif.first.jenisTugas, equals(JenisTugas.pasang));
    expect(d.tugasAktif.first.selesai, isFalse);
    expect(d.tugasSelesai.first.jenisTugas, equals(JenisTugas.bongkarPasang));
    expect(d.tugasSelesai.first.upah, equals(5000));
    expect(d.tugasSelesai.first.selesai, isTrue);
  });

  test('error 422 Laravel', () {
    final e = ApiException.fromResponse(
      422,
      File('test/fixtures/error_422.json').readAsStringSync(),
    );
    expect(e.statusCode, equals(422));
    expect(e.firstError('password'), isNotNull);
    expect(e.firstError('email'), isNull);
    expect(e.displayMessage, equals(e.firstError('password')));
    expect(e.isUnauthorized, isFalse);
  });

  test('error 403 dan 401 memakai pesan server / bawaan', () {
    final e403 = ApiException.fromResponse(
      403,
      File('test/fixtures/error_403.json').readAsStringSync(),
    );
    expect(
      e403.displayMessage,
      equals('Akses ditolak. Fitur ini khusus Admin.'),
    );

    final e401 = ApiException.fromResponse(401, '');
    expect(e401.isUnauthorized, isTrue);
    expect(
      e401.displayMessage,
      equals('Sesi berakhir. Silakan login kembali.'),
    );
  });

  test('respons HTML (server error) tidak membuat crash', () {
    final e = ApiException.fromResponse(
      500,
      '<html><body>Server Error</body></html>',
    );
    expect(e.statusCode, equals(500));
    expect(
      e.displayMessage,
      equals('Terjadi kesalahan di server. Coba lagi nanti.'),
    );
  });

  test('error jaringan', () {
    expect(ApiException.network().isNetworkError, isTrue);
  });

  test('JenisTugas.fromKode', () {
    expect(
      JenisTugas.fromKode('bongkar_pasang'),
      equals(JenisTugas.bongkarPasang),
    );
    expect(JenisTugas.fromKode(null), equals(JenisTugas.tidakIkut));
    expect(JenisTugas.fromKode('ngawur'), equals(JenisTugas.tidakIkut));
  });
}