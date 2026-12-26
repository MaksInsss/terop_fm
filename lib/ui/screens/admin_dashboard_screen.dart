import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/order.dart';
import '../../services/terop_api.dart';
import '../widgets/common.dart';
import '../widgets/order_card.dart';
import 'order_detail_screen.dart';
import 'order_form_screen.dart';
import 'order_history_screen.dart';
import 'product_list_screen.dart';
import 'worker_list_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late Future<List<Order>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<TeropApi>().orders();
  }

  void _reload() => setState(() {
    _future = context.read<TeropApi>().orders();
  });

  Future<void> _refresh() async {
    final f = context.read<TeropApi>().orders();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {
      // Error ditampilkan oleh AsyncBody.
    }
  }

  Future<void> _open(Widget screen, {String? successMessage}) async {
    final changed = await Navigator.of(context)
        .push<bool>(MaterialPageRoute<bool>(builder: (_) => screen));
    if (!mounted) return;
    if (changed == true) {
      _reload();
      if (successMessage != null) showSnack(context, successMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard Admin'),
        actions: const [AccountMenu()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(
          const OrderFormScreen(),
          successMessage: 'Nota pesanan berhasil disimpan!',
        ),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Pesanan'),
      ),
      body: ContentWrap(
        child: AsyncBody<List<Order>>(
          future: _future,
          onRetry: _reload,
          builder: (context, orders) {
            // Pesanan lunas pindah ke menu History.
            final aktif = orders.where((o) => !o.isLunas).toList();

            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _open(const WorkerListScreen()),
                        icon: const Icon(Icons.groups_outlined),
                        label: const Text('Pekerja'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _open(const ProductListScreen()),
                        icon: const Icon(Icons.inventory_2_outlined),
                        label: const Text('Produk'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await _open(const OrderHistoryScreen());
                          // Data bisa sudah berubah selagi History dibuka.
                          if (mounted) _reload();
                        },
                        icon: const Icon(Icons.history),
                        label: const Text('History'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Pesanan Belum Lunas',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (aktif.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: Text('Tidak ada pesanan yang belum lunas.'),
                      ),
                    ),
                  for (final o in aktif)
                    OrderCard(
                      order: o,
                      onChanged: _reload,
                      onTap: () => _open(OrderDetailScreen(orderId: o.id)),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}