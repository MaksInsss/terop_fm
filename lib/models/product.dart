import '../core/json_helpers.dart';

class Product {
  const Product({
    required this.id,
    required this.nama,
    required this.harga,
    this.deskripsi,
    this.hargaPasang = 0,
    this.hargaBongkar = 0,
  });

  factory Product.fromJson(Map<String, dynamic> j) => Product(
    id: asInt(j['id']),
    nama: asString(j['nama']),
    harga: asInt(j['harga']),
    deskripsi: asNullableString(j['deskripsi']),
    hargaPasang: asInt(j['harga_pasang']),
    hargaBongkar: asInt(j['harga_bongkar']),
  );

  final int id;
  final String nama;

  /// Harga sewa per unit.
  final int harga;
  final String? deskripsi;

  /// Upah pekerja per unit untuk tiap jenis tugas.
  final int hargaPasang;
  final int hargaBongkar;

  /// Isi body untuk POST/PUT (tanpa id).
  Map<String, dynamic> toJson() {
    final d = deskripsi?.trim();
    return {
      'nama': nama.trim(),
      'harga': harga,
      'deskripsi': (d == null || d.isEmpty) ? null : d,
      'harga_pasang': hargaPasang,
      'harga_bongkar': hargaBongkar,
    };
  }
}