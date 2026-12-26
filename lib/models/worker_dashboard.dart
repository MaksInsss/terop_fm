import '../core/format.dart';
import '../core/json_helpers.dart';
import 'jenis_tugas.dart';

/// Satu tugas milik pekerja yang sedang login.
class TugasPekerja {
  const TugasPekerja({
    required this.id,
    required this.orderId,
    required this.nomorNota,
    required this.namaPemesan,
    required this.tanggalDibutuhkan,
    required this.alamat,
    required this.jenisTugas,
    this.namaProduk = '',
    this.jumlah = 0,
    this.unit = const [],
    required this.upah,
    required this.selesai,
  });

  factory TugasPekerja.fromJson(Map<String, dynamic> j) => TugasPekerja(
    id: asInt(j['id']),
    orderId: asInt(j['order_id']),
    nomorNota: asString(j['nomor_nota']),
    namaPemesan: asString(j['nama_pemesan']),
    tanggalDibutuhkan: parseTanggal(asNullableString(j['tanggal_dibutuhkan'])),
    alamat: asString(j['alamat']),
    namaProduk: asString(j['nama_produk']),
    jumlah: asInt(j['jumlah']),
    unit: [for (final u in (j['unit'] as List? ?? const [])) asInt(u)],
    jenisTugas: JenisTugas.fromKode(asNullableString(j['jenis_tugas'])),
    upah: asInt(j['upah']),
    selesai: asBool(j['selesai']),
  );

  final int id;
  final int orderId;
  final String nomorNota;
  final String namaPemesan;
  final DateTime? tanggalDibutuhkan;
  final String alamat;
  final JenisTugas jenisTugas;
  final String namaProduk;
  final int jumlah;
  final List<int> unit;
  final int upah;
  final bool selesai;
}

class WorkerDashboard {
  const WorkerDashboard({
    required this.totalGaji,
    required this.pekerjaanSelesai,
    required this.pekerjaanAktif,
    required this.tugasAktif,
    required this.tugasSelesai,
  });

  factory WorkerDashboard.fromJson(Map<String, dynamic> j) => WorkerDashboard(
    totalGaji: asInt(j['total_gaji']),
    pekerjaanSelesai: asInt(j['pekerjaan_selesai']),
    pekerjaanAktif: asInt(j['pekerjaan_aktif']),
    tugasAktif: asMapList(j['tugas_aktif']).map(TugasPekerja.fromJson).toList(),
    tugasSelesai: asMapList(j['tugas_selesai'])
        .map(TugasPekerja.fromJson)
        .toList(),
  );

  final int totalGaji;
  final int pekerjaanSelesai;
  final int pekerjaanAktif;
  final List<TugasPekerja> tugasAktif;
  final List<TugasPekerja> tugasSelesai;
}