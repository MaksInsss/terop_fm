import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api_exception.dart';
import '../../state/auth_provider.dart';
import '../screens/profile_screen.dart';
import 'user_avatar.dart';

/// Memusatkan konten dan membatasi lebarnya agar enak dibaca di tablet/desktop/web.
class ContentWrap extends StatelessWidget {
  const ContentWrap({super.key, required this.child, this.maxWidth = 900});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

String errorText(Object e) =>
    e is ApiException ? e.displayMessage : 'Terjadi kesalahan: $e';

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

void showError(BuildContext context, Object e) =>
    showSnack(context, errorText(e));

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Ya',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

InputDecoration fieldDecoration(String label, {String? hint}) =>
    InputDecoration(
      labelText: label,
      hintText: hint,
      border: const OutlineInputBorder(),
    );

/// Dropdown bergaya kolom isian. Memakai DropdownButton di dalam InputDecorator
/// (API-nya stabil di semua versi Flutter).
class DropdownField<T> extends StatelessWidget {
  const DropdownField({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: fieldDecoration(label),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<T>(
        value: value,
        isExpanded: true,
        isDense: true,
        items: items,
        onChanged: onChanged,
      ),
    ),
  );
}

/// Menampilkan hasil Future dengan spinner, pesan error, dan tombol "Coba lagi".
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({
    super.key,
    required this.future,
    required this.builder,
    required this.onRetry,
  });

  final Future<T> future;
  final Widget Function(BuildContext context, T data) builder;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snap.hasError) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(errorText(snap.error!), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: onRetry,
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        );
      }
      return builder(context, snap.data as T);
    },
  );
}

/// Menu akun (Profil / Keluar) di AppBar.
class AccountMenu extends StatelessWidget {
  const AccountMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return PopupMenuButton<String>(
      tooltip: 'Akun',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: UserAvatar(
          name: user?.name ?? '',
          imageUrl: user?.avatarUrl,
          radius: 15,
        ),
      ),
      onSelected: (value) async {
        if (value == 'profil') {
          Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
        } else if (value == 'keluar') {
          final ok = await confirmDialog(
            context,
            title: 'Keluar',
            message: 'Yakin ingin keluar dari akun ini?',
            confirmLabel: 'Keluar',
          );
          if (ok && context.mounted) {
            await context.read<AuthProvider>().logout();
          }
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'profil', child: Text('Profil')),
        PopupMenuItem(value: 'keluar', child: Text('Keluar')),
      ],
    );
  }
}

/// Kotak kecil berisi label + nilai untuk kartu ringkasan.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}