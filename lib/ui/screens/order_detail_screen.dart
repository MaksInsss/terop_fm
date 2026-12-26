import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../models/jenis_tugas.dart';
import '../../models/order.dart';
import '../../services/nota_pdf.dart';
import '../../services/terop_api.dart';
import '../widgets/common.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final int orderId;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late Future<Order> _future;

  /// Salinan yang diedit di layar (pilihan tugas & centang selesai).
  List<PekerjaTugas> _edit = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Order> _load() async {
    final order = await context.read<TeropApi>().order(widget.orderId);
    _edit = List.of(order.pekerja);
    return order;
  }

  void _reload() => setState(() {
    _future = _load();
  });

  int _diNota(Order order, TugasBarang barang) =>
      order.upahBarang[barang.productId]?.jumlah ?? 0;

  /// Nomor unit yang dikerjakan; tanpa pilihan berarti semua unit.
  Set<int> _unit(Order order, TugasBarang barang, JenisTugas tugas) =>
      barang.unitTugas[tugas] ??
      {for (var u = 1; u <= _diNota(order, barang); u++) u};

  /// Upah satu pekerja untuk satu tugas: tarif tiap unit dibagi rata ke
  /// pekerja yang mengerjakan unit itu (sama seperti server).
  int _upahTampil(
    Order order,
    PekerjaTugas row,
    TugasBarang barang,
    JenisTugas tugas,
  ) {
    final saved = order.pekerja
        .where((p) => p.userId == row.userId)
        .firstOrNull
        ?.tugas
        .where((t) => t.productId == barang.productId)
        .firstOrNull;
    final borongan =
        (saved?.jenisTugas == barang.jenisTugas
            ? saved?.boronganTugas[tugas]
            : null) ??
        order.upahBarang[barang.productId]?.upah[tugas] ??
        0;
    final diNota = _diNota(order, barang);
    if (diNota == 0) return 0;

    var total = 0.0;
    for (final u in _unit(order, barang, tugas)) {
      var pekerja = 0;
      for (final p in _edit) {
        for (final b in p.tugas) {
          if (b.productId == barang.productId &&
              b.daftarTugas.contains(tugas) &&
              _unit(order, b, tugas).contains(u)) {
            pekerja++;
          }
        }
      }
      if (pekerja > 0) total += borongan / diNota / pekerja;
    }
    return (total + 0.000001).floor();
  }

  /// Checkbox selesai, dengan pilihan nomor unit di bawahnya.
  Widget _barisTugas(Order order, int i, int j, JenisTugas t) {
    final row = _edit[i];
    final barang = row.tugas[j];
    final dipilih = _unit(order, barang, t);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          dense: true,
          title: Text('${t.label} ${barang.namaProduk} selesai'),
          subtitle: Text(
            'Upah: ${formatRupiah(_upahTampil(order, row, barang, t))}',
          ),
          value: barang.selesaiTugas.contains(t),
          onChanged: (v) {
            final done = Set.of(barang.selesaiTugas);
            v == true ? done.add(t) : done.remove(t);
            _ubahTugas(i, j, barang.copyWith(selesaiTugas: done));
          },
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (var u = 1; u <= _diNota(order, barang); u++)
              FilterChip(
                label: Text('#$u'),
                selected: dipilih.contains(u),
                onSelected: (pilih) {
                  final baru = Set.of(dipilih);
                  pilih ? baru.add(u) : baru.remove(u);
                  // Minimal satu unit; untuk tidak ikut, pakai dropdown.
                  if (baru.isEmpty) return;
                  _ubahTugas(
                    i,
                    j,
                    barang.copyWith(unitTugas: {...barang.unitTugas, t: baru}),
                  );
                },
              ),
          ],
        ),
      ],
    );
  }

  void _ubahTugas(int i, int j, TugasBarang baru) => setState(() {
    final daftar = List.of(_edit[i].tugas)..[j] = baru;
    _edit[i] = _edit[i].copyWith(tugas: daftar);
  });

  /// Kartu satu pekerja: pilihan tugas untuk tiap barang di nota.
  Widget _pekerjaCard(BuildContext context, Order order, int i) {
    final row = _edit[i];
    var total = 0;
    for (final b in row.tugas) {
      for (final t in b.daftarTugas) {
        // Hanya tugas yang sudah dicentang yang dihitung.
        if (b.selesaiTugas.contains(t)) {
          total += _upahTampil(order, row, b, t);
        }
      }
    }

    return Card(
      key: ValueKey(row.userId),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(row.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            for (var j = 0; j < row.tugas.length; j++) ...[
              const SizedBox(height: 12),
              DropdownField<JenisTugas>(
                label: row.tugas[j].namaProduk,
                value: row.tugas[j].jenisTugas,
                items: [
                  for (final t in JenisTugas.values)
                    DropdownMenuItem(value: t, child: Text(t.label)),
                ],
                onChanged: (t) =>
                    _ubahTugas(i, j, row.tugas[j].copyWith(jenisTugas: t)),
              ),
              for (final t in row.tugas[j].daftarTugas)
                _barisTugas(order, i, j, t),
            ],
            const Divider(),
            Text('Total upah selesai: ${formatRupiah(total)}'),
          ],
        ),
      ),
    );
  }

  Future<void> _save(Order order) async {
    final api = context.read<TeropApi>();
    setState(() => _saving = true);
    try {
      final updated = await api.savePekerja(order.id, _edit);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _edit = List.of(updated.pekerja);
        _future = Future.value(updated);
      });
      showSnack(context, 'Status pekerja berhasil disimpan.');
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, e);
      }
    }
  }

  Future<void> _nota(Future<void> Function() aksi) async {
    try {
      await aksi();
    } catch (e) {
      if (mounted) showSnack(context, 'Gagal membuat PDF: $e');
    }
  }

  Widget _tombolNota(Order order) => Wrap(
    spacing: 12,
    runSpacing: 8,
    children: [
      FilledButton.icon(
        onPressed: () => _nota(() => cetakNota(order)),
        icon: const Icon(Icons.print_outlined),
        label: const Text('Cetak'),
      ),
      OutlinedButton.icon(
        onPressed: () => _nota(() => bagikanNotaPdf(order)),
        icon: const Icon(Icons.picture_as_pdf_outlined),
        label: const Text('Simpan / bagikan PDF'),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Pesanan')),
      body: ContentWrap(
        child: AsyncBody<Order>(
          future: _future,
          onRetry: _reload,
          builder: (context, order) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _tombolNota(order),
              const SizedBox(height: 12),
              _infoCard(order),
              const SizedBox(height: 16),
              _itemsCard(context, order),
              const SizedBox(height: 16),
              _pekerjaSection(context, order),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoCard(Order o) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(o.nomorNota, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          InfoRow('Pemesan', o.namaPemesan),
          InfoRow('Dibutuhkan', formatTanggal(o.tanggalDibutuhkan)),
          InfoRow('Alamat', o.alamat),
          InfoRow('Pembayaran', o.statusPembayaran),
          InfoRow('Kasir', o.namaKasir),
          if (o.catatan != null && o.catatan!.isNotEmpty)
            InfoRow('Catatan', o.catatan!),
        ],
      ),
    ),
  );

  Widget _itemsCard(BuildContext context, Order o) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Barang', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final i in o.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${i.namaProduk}\n${i.jumlah} x ${formatRupiah(i.hargaSatuan)}',
                    ),
                  ),
                  Text(formatRupiah(i.subtotal)),
                ],
              ),
            ),
          const Divider(),
          if (o.diskon > 0) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Subtotal'),
                Text(formatRupiah(o.totalBayar + o.diskon)),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Diskon'),
                Text('- ${formatRupiah(o.diskon)}'),
              ],
            ),
            const SizedBox(height: 4),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                formatRupiah(o.totalBayar),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _pekerjaSection(BuildContext context, Order order) {
    if (_edit.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Belum ada pekerja. Tambahkan pekerja lewat menu Pekerja di dashboard.',
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Status Pekerja', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (var i = 0; i < _edit.length; i++) _pekerjaCard(context, order, i),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _saving ? null : () => _save(order),
          child: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Simpan status pekerja'),
        ),
      ],
    );
  }
}