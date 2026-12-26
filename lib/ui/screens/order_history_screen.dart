import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/order.dart';
import '../../services/terop_api.dart';
import '../widgets/common.dart';
import '../widgets/order_card.dart';
import 'order_detail_screen.dart';

/// Daftar pesanan yang sudah lunas.
class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('History Pesanan')),
      body: ContentWrap(
        child: AsyncBody<List<Order>>(
          future: _future,
          onRetry: _reload,
          builder: (context, orders) {
            final lunas = orders.where((o) => o.isLunas).toList();

            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (lunas.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: Text('Belum ada pesanan lunas.')),
                    ),
                  for (final o in lunas)
                    OrderCard(
                      order: o,
                      onChanged: _reload,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => OrderDetailScreen(orderId: o.id),
                        ),
                      ),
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
