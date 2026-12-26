import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../models/product.dart';
import '../../services/terop_api.dart';
import '../widgets/common.dart';
import 'product_form_screen.dart';

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  late Future<List<Product>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<TeropApi>().products();
  }

  void _reload() =>
      setState(() => _future = context.read<TeropApi>().products());

  Future<void> _edit([Product? product]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ProductFormScreen(product: product),
      ),
    );
    if (!mounted || saved != true) return;
    _reload();
    showSnack(
      context,
      product == null
          ? 'Produk berhasil ditambahkan.'
          : 'Produk berhasil diperbarui.',
    );
  }

  Future<void> _delete(Product p) async {
    final api = context.read<TeropApi>();
    final ok = await confirmDialog(
      context,
      title: 'Hapus produk',
      message: 'Hapus "${p.nama}"?',
      confirmLabel: 'Hapus',
    );
    if (!ok || !mounted) return;
    try {
      await api.deleteProduct(p.id);
      if (!mounted) return;
      _reload();
      showSnack(context, 'Produk berhasil dihapus.');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Daftar Produk')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _edit,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Produk'),
      ),
      body: ContentWrap(
        child: AsyncBody<List<Product>>(
          future: _future,
          onRetry: _reload,
          builder: (context, products) {
            if (products.isEmpty) {
              return const Center(child: Text('Belum ada produk.'));
            }
            return RefreshIndicator(
              onRefresh: () async => _reload(),
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: products.length,
                itemBuilder: (context, i) {
                  final p = products[i];
                  return Card(
                    child: ListTile(
                      isThreeLine: true,
                      title: Text(
                        p.nama,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Sewa ${formatRupiah(p.harga)}\n'
                        'Upah: pasang ${formatRupiah(p.hargaPasang)} - '
                        'bongkar ${formatRupiah(p.hargaBongkar)}',
                      ),
                      onTap: () => _edit(p),
                      trailing: IconButton(
                        tooltip: 'Hapus',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(p),
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}