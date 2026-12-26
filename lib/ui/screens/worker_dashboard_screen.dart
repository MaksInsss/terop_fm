import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../models/worker_dashboard.dart';
import '../../services/terop_api.dart';
import '../../state/auth_provider.dart';
import '../widgets/common.dart';

class WorkerDashboardScreen extends StatefulWidget {
  const WorkerDashboardScreen({super.key});

  @override
  State<WorkerDashboardScreen> createState() => _WorkerDashboardScreenState();
}

class _WorkerDashboardScreenState extends State<WorkerDashboardScreen> {
  late Future<WorkerDashboard> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<TeropApi>().workerDashboard();
  }

  void _reload() =>
      setState(() => _future = context.read<TeropApi>().workerDashboard());

  Future<void> _refresh() async {
    final f = context.read<TeropApi>().workerDashboard();
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {
      // Error ditampilkan oleh AsyncBody.
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = context.watch<AuthProvider>().user?.name ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard Pekerja'),
        actions: const [AccountMenu()],
      ),
      body: ContentWrap(
        child: AsyncBody<WorkerDashboard>(
          future: _future,
          onRetry: _reload,
          builder: (context, d) => RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Selamat datang, $name!',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _SummaryCard(
                        label: 'Total gaji terkumpul',
                        value: formatRupiah(d.totalGaji),
                        icon: Icons.payments_outlined,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _SummaryCard(
                        label: 'Pekerjaan selesai',
                        value: '${d.pekerjaanSelesai}',
                        icon: Icons.task_alt,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  'Tugas aktif',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (d.tugasAktif.isEmpty)
                  const _Empty('Belum ada tugas aktif.'),
                for (final t in d.tugasAktif) _TugasCard(tugas: t),
                const SizedBox(height: 24),
                Text(
                  'Tugas selesai',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (d.tugasSelesai.isEmpty)
                  const _Empty('Belum ada tugas yang selesai.'),
                for (final t in d.tugasSelesai) _TugasCard(tugas: t),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 8),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    ),
  );
}

class _TugasCard extends StatelessWidget {
  const _TugasCard({required this.tugas});

  final TugasPekerja tugas;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      isThreeLine: true,
      leading: Icon(tugas.selesai ? Icons.check_circle : Icons.schedule),
      title: Text(
        '${tugas.jenisTugas.label} ${tugas.namaProduk} ${tugas.unit.map((u) => '#$u').join(', ')} - ${tugas.namaPemesan}',
      ),
      subtitle: Text(
        '${tugas.nomorNota}\n'
        '${formatTanggal(tugas.tanggalDibutuhkan)} - ${tugas.alamat}',
      ),
      trailing: Text(
        formatRupiah(tugas.upah),
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(text),
  );
}