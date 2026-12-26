import '../core/format.dart';
import '../core/json_helpers.dart';
import 'jenis_tugas.dart';

/// Pilihan status pembayaran (harus sama dengan Order::STATUS_PEMBAYARAN di Laravel).
const statusPembayaranList = ['Belum Bayar', 'DP (Uang Muka)', 'Lunas'];

class OrderItem {
  const OrderItem({
    required this.id,
    required this.productId,
    required this.namaProduk,
    required this.jumlah,
    required this.hargaSatuan,
    required this.subtotal,
  });

  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
    id: asInt(j['id']),
    productId: asInt(j['product_id']),
    namaProduk: asString(j['nama_produk'], '(produk dihapus)'),
    jumlah: asInt(j['jumlah']),
    hargaSatuan: asInt(j['harga_satuan']),
    subtotal: asInt(j['subtotal']),
  );

  final int id;
  final int productId;
  final String namaProduk;
  final int jumlah;
  final int hargaSatuan;
  final int subtotal;
}

/// Tugas seorang pekerja untuk satu barang di nota.
class TugasBarang {
  const TugasBarang({
    required this.productId,
    required this.namaProduk,
    required this.jenisTugas,
    this.selesaiTugas = const {},
    this.upahTugas = const {},
    this.unitTugas = const {},
    this.boronganTugas = const {},
  });

  factory TugasBarang.fromJson(Map<String, dynamic> j) {
    final rincian = asMapList(j['rincian']);
    JenisTugas jenis(Map<String, dynamic> t) =>
        JenisTugas.fromKode(asNullableString(t['jenis_tugas']));

    return TugasBarang(
      productId: asInt(j['product_id']),
      namaProduk: asString(j['nama_produk']),
      jenisTugas: JenisTugas.fromKode(asNullableString(j['jenis_tugas'])),
      selesaiTugas: {
        for (final t in rincian)
          if (asBool(t['selesai'])) jenis(t),
      },
      upahTugas: {for (final t in rincian) jenis(t): asInt(t['upah'])},
      unitTugas: {
        for (final t in rincian)
          jenis(t): {
            for (final u in (t['unit'] as List? ?? const [])) asInt(u),
          },
      },
      boronganTugas: {for (final t in rincian) jenis(t): asInt(t['borongan'])},
    );
  }

  final int productId;
  final String namaProduk;
  final JenisTugas jenisTugas;
  final Set<JenisTugas> selesaiTugas;

  /// Upah tersimpan untuk tiap tugas.
  final Map<JenisTugas, int> upahTugas;

  /// Nomor unit yang dikerjakan per tugas; kosong berarti semua unit.
  final Map<JenisTugas, Set<int>> unitTugas;

  /// Total upah barang ini (sebelum dibagi) yang terkunci per tugas.
  final Map<JenisTugas, int> boronganTugas;

  /// Bongkar Pasang terdiri dari dua tugas yang dikonfirmasi terpisah.
  List<JenisTugas> get daftarTugas => switch (jenisTugas) {
    JenisTugas.tidakIkut => const [],
    JenisTugas.bongkarPasang => const [JenisTugas.pasang, JenisTugas.bongkar],
    _ => [jenisTugas],
  };

  TugasBarang copyWith({
    JenisTugas? jenisTugas,
    Set<JenisTugas>? selesaiTugas,
    Map<JenisTugas, Set<int>>? unitTugas,
  }) => TugasBarang(
    productId: productId,
    namaProduk: namaProduk,
    jenisTugas: jenisTugas ?? this.jenisTugas,
    selesaiTugas: selesaiTugas ?? this.selesaiTugas,
    upahTugas: upahTugas,
    unitTugas: unitTugas ?? this.unitTugas,
    boronganTugas: boronganTugas,
  );

  Map<String, dynamic> toJson() => {
    'product_id': productId,
    'jenis_tugas': jenisTugas.kode,
    'selesai_tugas': {
      for (final t in daftarTugas) t.kode: selesaiTugas.contains(t),
    },
    'unit_tugas': {
      for (final t in daftarTugas)
        if (unitTugas[t] != null) t.kode: unitTugas[t]!.toList()..sort(),
    },
  };
}

/// Perkiraan upah satu barang: per pilihan tugas, dan pembagian paketnya.
class UpahBarang {
  const UpahBarang({required this.upah, required this.paket, this.jumlah = 0});

  factory UpahBarang.fromJson(Map<String, dynamic> j) {
    Map<JenisTugas, int> baca(Object? data) => {
      for (final e in asMap(data).entries)
        JenisTugas.fromKode(e.key): asInt(e.value),
    };
    return UpahBarang(
      upah: baca(j['upah']),
      paket: baca(j['paket']),
      jumlah: asInt(j['jumlah']),
    );
  }

  final Map<JenisTugas, int> upah;
  final Map<JenisTugas, int> paket;

  /// Jumlah barang ini di nota.
  final int jumlah;
}

/// Satu pekerja pada satu pesanan (baris "Status Pekerja").
class PekerjaTugas {
  const PekerjaTugas({
    required this.userId,
    required this.name,
    required this.jenisTugas,
    required this.upah,
    required this.selesai,
    this.tugas = const [],
  });

  factory PekerjaTugas.fromJson(Map<String, dynamic> j) => PekerjaTugas(
    userId: asInt(j['user_id']),
    name: asString(j['name']),
    jenisTugas: JenisTugas.fromKode(asNullableString(j['jenis_tugas'])),
    upah: asInt(j['upah']),
    selesai: asBool(j['selesai']),
    tugas: asMapList(j['tugas']).map(TugasBarang.fromJson).toList(),
  );

  final int userId;
  final String name;

  /// Ringkasan seluruh barang.
  final JenisTugas jenisTugas;
  final int upah;
  final bool selesai;

  /// Tugas untuk tiap barang di nota.
  final List<TugasBarang> tugas;

  bool get ikut => jenisTugas != JenisTugas.tidakIkut;

  PekerjaTugas copyWith({
    JenisTugas? jenisTugas,
    bool? selesai,
    List<TugasBarang>? tugas,
  }) => PekerjaTugas(
    userId: userId,
    name: name,
    jenisTugas: jenisTugas ?? this.jenisTugas,
    upah: upah,
    selesai: selesai ?? this.selesai,
    tugas: tugas ?? this.tugas,
  );

  /// Isi body untuk PUT /orders/{id}/pekerja.
  Map<String, dynamic> toJson() => {
    'user_id': userId,
    if (tugas.isEmpty) ...{
      'jenis_tugas': jenisTugas.kode,
      'selesai': ikut && selesai,
    } else
      'tugas': [for (final t in tugas) t.toJson()],
  };
}

class Order {
  /// Sudah dibayar penuh: tampil di History, bukan di dashboard.
  bool get isLunas => statusPembayaran == 'Lunas';

  const Order({
    required this.id,
    required this.nomorNota,
    required this.namaKasir,
    required this.namaPemesan,
    required this.tanggalDibutuhkan,
    required this.alamat,
    required this.statusPembayaran,
    required this.totalBayar,
    this.diskon = 0,
    this.catatan,
    this.createdAt,
    this.items = const [],
    this.upahPerTugas = const {},
    this.upahBarang = const {},
    this.pekerja = const [],
  });

  /// Dipakai untuk daftar (tanpa items/pekerja) maupun detail.
  factory Order.fromJson(Map<String, dynamic> j) {
    final upah = asMap(j['upah_per_tugas']);
    return Order(
      id: asInt(j['id']),
      nomorNota: asString(j['nomor_nota']),
      namaKasir: asString(j['nama_kasir']),
      namaPemesan: asString(j['nama_pemesan']),
      tanggalDibutuhkan: parseTanggal(
        asNullableString(j['tanggal_dibutuhkan']),
      ),
      alamat: asString(j['alamat']),
      statusPembayaran: asString(j['status_pembayaran']),
      catatan: asNullableString(j['catatan']),
      totalBayar: asInt(j['total_bayar']),
      diskon: asInt(j['diskon']),
      createdAt: DateTime.tryParse(asString(j['created_at'])),
      items: asMapList(j['items']).map(OrderItem.fromJson).toList(),
      upahPerTugas: {
        for (final t in JenisTugas.values)
          if (t != JenisTugas.tidakIkut && upah.containsKey(t.kode))
            t: asInt(upah[t.kode]),
      },
      upahBarang: {
        for (final u in asMapList(j['upah_barang']))
          asInt(u['product_id']): UpahBarang.fromJson(u),
      },
      pekerja: asMapList(j['pekerja']).map(PekerjaTugas.fromJson).toList(),
    );
  }

  final int id;
  final String nomorNota;
  final String namaKasir;
  final String namaPemesan;
  final DateTime? tanggalDibutuhkan;
  final String alamat;
  final String statusPembayaran;
  final String? catatan;
  final int totalBayar;

  /// Potongan harga dalam rupiah; [totalBayar] sudah dikurangi.
  final int diskon;
  final DateTime? createdAt;

  /// Perkiraan upah, dikelompokkan per id produk.
  final Map<int, UpahBarang> upahBarang;
  final List<OrderItem> items;

  /// Upah per pekerja untuk tiap jenis tugas, dihitung server.
  final Map<JenisTugas, int> upahPerTugas;
  final List<PekerjaTugas> pekerja;
}

/// Satu baris barang pada form nota baru.
class OrderItemDraft {
  const OrderItemDraft({required this.productId, required this.jumlah});

  final int productId;
  final int jumlah;

  Map<String, dynamic> toJson() => {'product_id': productId, 'jumlah': jumlah};
}

/// Isi form "Buat Pesanan Baru". Nomor nota, kasir dan total diisi server.
class OrderDraft {
  const OrderDraft({
    required this.namaPemesan,
    required this.tanggalDibutuhkan,
    required this.alamat,
    required this.statusPembayaran,
    required this.items,
    this.catatan,
    this.diskon = 0,
  });

  final String namaPemesan;
  final DateTime tanggalDibutuhkan;
  final String alamat;
  final String statusPembayaran;
  final String? catatan;
  final List<OrderItemDraft> items;
  final int diskon;

  Map<String, dynamic> toJson() {
    final c = catatan?.trim();
    return {
      'nama_pemesan': namaPemesan.trim(),
      'tanggal_dibutuhkan': formatTanggalApi(tanggalDibutuhkan),
      'alamat': alamat.trim(),
      'status_pembayaran': statusPembayaran,
      'catatan': (c == null || c.isEmpty) ? null : c,
      'items': items.map((i) => i.toJson()).toList(),
      'diskon': diskon,
    };
  }
}