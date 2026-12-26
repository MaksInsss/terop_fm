import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../services/terop_api.dart';
import '../../state/auth_provider.dart';
import '../widgets/common.dart';

/// Form "Nota Kasir" untuk membuat atau mengedit pesanan.
/// Menutup dengan `true` bila tersimpan.
class OrderFormScreen extends StatefulWidget {
  const OrderFormScreen({super.key, this.orderId});

  /// Null berarti pesanan baru.
  final int? orderId;

  @override
  State<OrderFormScreen> createState() => _OrderFormScreenState();
}

/// Satu baris barang di form. [key] menjaga state tiap baris saat ada yang dihapus.
class _ItemRow {
  final Object key = Object();
  Product? product;
  int jumlah = 1;

  /// Barang dari nota lama: harganya terkunci selama produknya sama.
  int? productIdLama;
  int hargaLama = 0;

  int get harga => product == null
      ? 0
      : (product!.id == productIdLama ? hargaLama : product!.harga);
}

class _OrderFormScreenState extends State<OrderFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _pemesan = TextEditingController();
  final _alamat = TextEditingController();
  final _catatan = TextEditingController();
  final _diskon = TextEditingController();
  final _tanggal = TextEditingController();

  late Future<List<Product>> _productsFuture;
  DateTime? _tanggalDibutuhkan;
  String _status = statusPembayaranList.first;
  final List<_ItemRow> _rows = [_ItemRow()];
  bool _saving = false;

  /// Kasir asli nota yang sedang diedit.
  String? _kasirLama;

  bool get _editing => widget.orderId != null;

  @override
  void initState() {
    super.initState();
    _productsFuture = _load();
  }

  /// Ambil daftar produk; saat edit, isi juga form dari pesanannya.
  Future<List<Product>> _load() async {
    final api = context.read<TeropApi>();
    final products = await api.products();
    final id = widget.orderId;
    if (id == null) return products;

    final o = await api.order(id);
    if (!mounted) return products;

    _kasirLama = o.namaKasir;
    _pemesan.text = o.namaPemesan;
    _alamat.text = o.alamat;
    _catatan.text = o.catatan ?? '';
    _diskon.text = o.diskon > 0 ? '${o.diskon}' : '';
    _tanggalDibutuhkan = o.tanggalDibutuhkan;
    _tanggal.text = o.tanggalDibutuhkan == null
        ? ''
        : formatTanggal(o.tanggalDibutuhkan);
    if (statusPembayaranList.contains(o.statusPembayaran)) {
      _status = o.statusPembayaran;
    }
    _rows
      ..clear()
      ..addAll(_barisDari(o.items, products));
    return products;
  }

  @override
  void dispose() {
    _pemesan.dispose();
    _alamat.dispose();
    _catatan.dispose();
    _diskon.dispose();
    _tanggal.dispose();
    super.dispose();
  }

  /// Nota lama bisa memuat barang yang sama dua kali: gabungkan jumlahnya.
  List<_ItemRow> _barisDari(List<OrderItem> items, List<Product> products) {
    final baris = <int, _ItemRow>{};
    for (final i in items) {
      final ada = baris[i.productId];
      if (ada != null) {
        ada.jumlah += i.jumlah;
        continue;
      }
      baris[i.productId] = _ItemRow()
        ..product = products.where((p) => p.id == i.productId).firstOrNull
        ..jumlah = i.jumlah
        ..productIdLama = i.productId
        ..hargaLama = i.hargaSatuan;
    }
    return baris.values.toList();
  }

  int get _subtotal => _rows.fold(0, (sum, r) => sum + r.harga * r.jumlah);
  int get _nilaiDiskon => int.tryParse(_diskon.text) ?? 0;
  int get _total => _nilaiDiskon > _subtotal ? 0 : _subtotal - _nilaiDiskon;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _tanggalDibutuhkan ?? now,
      // Pesanan lama boleh bertanggal lebih dari setahun lalu.
      firstDate: DateTime(
        (_tanggalDibutuhkan != null && _tanggalDibutuhkan!.year < now.year - 1)
            ? _tanggalDibutuhkan!.year
            : now.year - 1,
      ),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return;
    setState(() {
      _tanggalDibutuhkan = picked;
      _tanggal.text = formatTanggal(picked);
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (_rows.any((r) => r.product == null)) {
      showSnack(context, 'Pilih produk untuk setiap baris barang.');
      return;
    }
    if (_rows.any((r) => r.jumlah < 1)) {
      showSnack(context, 'Jumlah barang minimal 1.');
      return;
    }

    final api = context.read<TeropApi>();
    final draft = OrderDraft(
      namaPemesan: _pemesan.text,
      tanggalDibutuhkan: _tanggalDibutuhkan!,
      alamat: _alamat.text,
      statusPembayaran: _status,
      catatan: _catatan.text,
      diskon: _nilaiDiskon,
      items: [
        for (final r in _rows)
          OrderItemDraft(productId: r.product!.id, jumlah: r.jumlah),
      ],
    );

    setState(() => _saving = true);
    try {
      final id = widget.orderId;
      if (id == null) {
        await api.createOrder(draft);
      } else {
        await api.updateOrder(id, draft);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final kasir = _kasirLama ?? context.watch<AuthProvider>().user?.name ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit Pesanan' : 'Nota Kasir Baru'),
      ),
      body: ContentWrap(
        maxWidth: 700,
        child: AsyncBody<List<Product>>(
          future: _productsFuture,
          onRetry: () => setState(() {
            _productsFuture = _load();
          }),
          builder: (context, products) {
            if (products.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Belum ada produk. Tambahkan produk dulu di menu Produk sebelum membuat pesanan.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    initialValue: _editing
                        ? 'Tidak berubah'
                        : 'Otomatis saat disimpan',
                    enabled: false,
                    decoration: fieldDecoration('Nomor nota'),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    initialValue: kasir,
                    enabled: false,
                    decoration: fieldDecoration('Kasir'),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _pemesan,
                    textCapitalization: TextCapitalization.words,
                    decoration: fieldDecoration('Nama pemesan'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Nama pemesan wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _tanggal,
                    readOnly: true,
                    onTap: _pickDate,
                    decoration: fieldDecoration('Tanggal dibutuhkan').copyWith(
                      suffixIcon: const Icon(Icons.calendar_today_outlined),
                    ),
                    validator: (_) =>
                        _tanggalDibutuhkan == null ? 'Pilih tanggal' : null,
                  ),
                  const SizedBox(height: 16),
                  DropdownField<String>(
                    label: 'Status pembayaran',
                    value: _status,
                    items: [
                      for (final s in statusPembayaranList)
                        DropdownMenuItem(value: s, child: Text(s)),
                    ],
                    onChanged: (v) => setState(() => _status = v ?? _status),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _alamat,
                    maxLines: 2,
                    decoration: fieldDecoration('Alamat pemasangan'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Alamat wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _catatan,
                    maxLines: 2,
                    decoration: fieldDecoration('Catatan (opsional)'),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Barang yang disewa',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < _rows.length; i++)
                    _buildRow(products, _rows[i], canRemove: _rows.length > 1),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      // Mati bila semua produk sudah punya baris.
                      onPressed: _rows.length < products.length
                          ? () => setState(() => _rows.add(_ItemRow()))
                          : null,
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah barang'),
                    ),
                  ),
                  const Divider(height: 32),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Subtotal'),
                      Text(formatRupiah(_subtotal)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _diskon,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: fieldDecoration('Diskon (Rp, opsional)'),
                    onChanged: (_) => setState(() {}),
                    validator: (_) => _nilaiDiskon > _subtotal
                        ? 'Diskon melebihi subtotal'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total bayar',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        formatRupiah(_total),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_editing ? 'Simpan perubahan' : 'Simpan nota'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildRow(
    List<Product> products,
    _ItemRow row, {
    required bool canRemove,
  }) {
    return Card(
      key: ValueKey(row.key),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            DropdownField<Product>(
              label: 'Produk',
              value: row.product,
              items: [
                // Barang yang sudah dipilih di baris lain disembunyikan.
                for (final p in products.where(
                  (p) => !_rows.any((r) => r != row && r.product?.id == p.id),
                ))
                  DropdownMenuItem(
                    value: p,
                    child: Text(
                      '${p.nama} - ${formatRupiah(p.harga)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (p) => setState(() => row.product = p),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: row.jumlah.toString(),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: fieldDecoration('Jumlah'),
                    onChanged: (v) =>
                        setState(() => row.jumlah = int.tryParse(v) ?? 0),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    formatRupiah(row.harga * row.jumlah),
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus baris',
                  onPressed: canRemove
                      ? () => setState(() => _rows.remove(row))
                      : null,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}