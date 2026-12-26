import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/product.dart';
import '../../services/terop_api.dart';
import '../widgets/common.dart';

/// Tambah (product == null) atau ubah produk. Menutup dengan `true` bila tersimpan.
class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.product});

  final Product? product;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nama;
  late final TextEditingController _harga;
  late final TextEditingController _pasang;
  late final TextEditingController _bongkar;
  late final TextEditingController _deskripsi;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    String num(int? v) => v == null ? '' : v.toString();
    _nama = TextEditingController(text: p?.nama ?? '');
    _harga = TextEditingController(text: num(p?.harga));
    _pasang = TextEditingController(text: num(p?.hargaPasang));
    _bongkar = TextEditingController(text: num(p?.hargaBongkar));
    _deskripsi = TextEditingController(text: p?.deskripsi ?? '');
  }

  @override
  void dispose() {
    for (final c in [_nama, _harga, _pasang, _bongkar, _deskripsi]) {
      c.dispose();
    }
    super.dispose();
  }

  int _int(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final api = context.read<TeropApi>();
    final product = Product(
      id: widget.product?.id ?? 0,
      nama: _nama.text,
      harga: _int(_harga),
      deskripsi: _deskripsi.text,
      hargaPasang: _int(_pasang),
      hargaBongkar: _int(_bongkar),
    );

    setState(() => _saving = true);
    try {
      if (widget.product == null) {
        await api.createProduct(product);
      } else {
        await api.updateProduct(product);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, e);
      }
    }
  }

  Widget _numberField(
    TextEditingController c,
    String label, {
    bool required = true,
  }) {
    return TextFormField(
      controller: c,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: fieldDecoration(label),
      validator: (v) => (required && (v == null || v.trim().isEmpty))
          ? '$label wajib diisi'
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.product != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Ubah Produk' : 'Tambah Produk')),
      body: ContentWrap(
        maxWidth: 600,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _nama,
                textCapitalization: TextCapitalization.sentences,
                decoration: fieldDecoration('Nama produk'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama produk wajib diisi'
                    : null,
              ),
              const SizedBox(height: 16),
              _numberField(_harga, 'Harga sewa (Rp)'),
              const SizedBox(height: 24),
              Text(
                'Upah pekerja per unit',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              _numberField(_pasang, 'Upah pasang (Rp)'),
              const SizedBox(height: 16),
              _numberField(_bongkar, 'Upah bongkar (Rp)'),
              const SizedBox(height: 24),
              TextFormField(
                controller: _deskripsi,
                maxLines: 3,
                decoration: fieldDecoration('Deskripsi (opsional)'),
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
                    : const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}