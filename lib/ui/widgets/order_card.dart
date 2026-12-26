import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../models/order.dart';
import '../../services/terop_api.dart';
import '../screens/order_form_screen.dart';
import 'common.dart';

enum _Aksi { edit, status, hapus }

/// Kartu ringkas satu pesanan, dipakai di dashboard admin dan History.
class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.order,
    required this.onTap,
    required this.onChanged,
  });

  final Order order;
  final VoidCallback onTap;

  /// Dipanggil setelah pesanan diubah atau dihapus agar daftar dimuat ulang.
  final VoidCallback onChanged;

  Future<void> _edit(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => OrderFormScreen(orderId: order.id),
      ),
    );
    if (saved != true) return;
    onChanged();
    messenger.showSnackBar(
      const SnackBar(content: Text('Pesanan berhasil diperbarui.')),
    );
  }

  Future<void> _changeStatus(BuildContext context) async {
    final api = context.read<TeropApi>();
    final messenger = ScaffoldMessenger.of(context);
    final status = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Status pembayaran'),
        children: [
          for (final s in statusPembayaranList)
            ListTile(
              title: Text(s),
              trailing: s == order.statusPembayaran
                  ? const Icon(Icons.check)
                  : null,
              onTap: () => Navigator.pop(ctx, s),
            ),
        ],
      ),
    );
    if (status == null || status == order.statusPembayaran) return;

    try {
      await api.updateStatusPembayaran(order.id, status);
      onChanged();
      messenger.showSnackBar(
        SnackBar(content: Text('Status diubah menjadi $status.')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(e))));
    }
  }

  Future<void> _delete(BuildContext context) async {
    final api = context.read<TeropApi>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirmDialog(
      context,
      title: 'Hapus pesanan',
      message:
          'Pesanan ${order.nomorNota} beserta tugas dan upah pekerja di '
          'dalamnya akan dihapus permanen.',
      confirmLabel: 'Hapus',
    );
    if (!ok) return;

    try {
      await api.deleteOrder(order.id);
      onChanged();
      messenger.showSnackBar(
        const SnackBar(content: Text('Pesanan berhasil dihapus.')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: onTap,
        isThreeLine: true,
        title: Text(
          order.nomorNota,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '${order.namaPemesan}\n'
          'Dibutuhkan ${formatTanggal(order.tanggalDibutuhkan)} - ${order.statusPembayaran}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              formatRupiah(order.totalBayar),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            PopupMenuButton<_Aksi>(
              tooltip: 'Aksi pesanan',
              onSelected: (aksi) => switch (aksi) {
                _Aksi.edit => _edit(context),
                _Aksi.status => _changeStatus(context),
                _Aksi.hapus => _delete(context),
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: _Aksi.edit,
                  child: Text('Edit / tambah barang'),
                ),
                PopupMenuItem(
                  value: _Aksi.status,
                  child: Text('Ubah status pembayaran'),
                ),
                PopupMenuItem(value: _Aksi.hapus, child: Text('Hapus')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
