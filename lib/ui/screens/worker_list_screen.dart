import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/user.dart';
import '../../services/terop_api.dart';
import '../widgets/common.dart';
import 'worker_form_screen.dart';

class WorkerListScreen extends StatefulWidget {
  const WorkerListScreen({super.key});

  @override
  State<WorkerListScreen> createState() => _WorkerListScreenState();
}

class _WorkerListScreenState extends State<WorkerListScreen> {
  late Future<List<User>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<TeropApi>().workers();
  }

  void _reload() =>
      setState(() => _future = context.read<TeropApi>().workers());

  Future<void> _add() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const WorkerFormScreen()),
    );
    if (!mounted || created != true) return;
    _reload();
    showSnack(context, 'Akun berhasil dibuat.');
  }

  Future<void> _delete(User u) async {
    final api = context.read<TeropApi>();
    final ok = await confirmDialog(
      context,
      title: 'Hapus pekerja',
      message:
          'Hapus akun "${u.name}"? Riwayat tugas dan upahnya ikut terhapus.',
      confirmLabel: 'Hapus',
    );
    if (!ok || !mounted) return;
    try {
      await api.deleteUser(u.id);
      if (!mounted) return;
      _reload();
      showSnack(context, 'Pekerja berhasil dihapus.');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Pekerja')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: const Text('Tambah Pekerja'),
      ),
      body: ContentWrap(
        child: AsyncBody<List<User>>(
          future: _future,
          onRetry: _reload,
          builder: (context, users) {
            if (users.isEmpty) {
              return const Center(child: Text('Belum ada pekerja.'));
            }
            return RefreshIndicator(
              onRefresh: () async => _reload(),
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: users.length,
                itemBuilder: (context, i) {
                  final u = users[i];
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Text(
                          u.name.isEmpty ? '?' : u.name[0].toUpperCase(),
                        ),
                      ),
                      title: Text(u.name),
                      subtitle: Text(u.email),
                      trailing: IconButton(
                        tooltip: 'Hapus',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(u),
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
