import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../../services/terop_api.dart';
import '../../state/auth_provider.dart';
import '../widgets/change_email_dialog.dart';
import '../widgets/change_password_dialog.dart';
import '../widgets/common.dart';
import '../widgets/delete_account_dialog.dart';
import '../widgets/user_avatar.dart';

enum _AvatarAction { camera, gallery, remove }

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  /// Batas server untuk foto profil (2 MB).
  static const _maxAvatarBytes = 2 * 1024 * 1024;

  final _profileKey = GlobalKey<FormState>();
  final _passwordKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _about;
  final _current = TextEditingController();
  late final Future<PackageInfo> _packageInfo;

  bool _savingProfile = false;
  bool _checkingPassword = false;
  bool _busyAvatar = false;
  bool _hidePasswords = true;

  /// Pemotong foto hanya tersedia di Android, iOS, dan web.
  bool get _canCrop =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _name = TextEditingController(text: user?.name ?? '');
    _email = TextEditingController(text: user?.email ?? '');
    _about = TextEditingController(text: user?.about ?? '');
    _packageInfo = PackageInfo.fromPlatform();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _about.dispose();
    _current.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ foto profil

  Future<void> _changeAvatar() async {
    if (_busyAvatar) return;
    final hasAvatar = context.read<AuthProvider>().user?.hasAvatar ?? false;
    final canCamera = _picker.supportsImageSource(ImageSource.camera);

    final action = await showModalBottomSheet<_AvatarAction>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canCamera)
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Ambil foto'),
                onTap: () => Navigator.pop(ctx, _AvatarAction.camera),
              ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(kIsWeb ? 'Pilih dari berkas' : 'Pilih dari galeri'),
              onTap: () => Navigator.pop(ctx, _AvatarAction.gallery),
            ),
            if (hasAvatar)
              ListTile(
                leading: Icon(
                  Icons.delete_outline,
                  color: Theme.of(ctx).colorScheme.error,
                ),
                title: Text(
                  'Hapus foto',
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
                onTap: () => Navigator.pop(ctx, _AvatarAction.remove),
              ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;

    switch (action) {
      case _AvatarAction.camera:
        await _pickAndUpload(ImageSource.camera);
      case _AvatarAction.gallery:
        await _pickAndUpload(ImageSource.gallery);
      case _AvatarAction.remove:
        await _removeAvatar();
    }
  }

  Future<void> _pickAndUpload(ImageSource source) async {
    final api = context.read<TeropApi>();
    final auth = context.read<AuthProvider>();
    final scheme = Theme.of(context).colorScheme;

    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 90,
      );
      if (picked == null || !mounted) return;

      var file = picked;
      if (_canCrop) {
        final cropped = await ImageCropper().cropImage(
          sourcePath: picked.path,
          aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
          maxWidth: 800,
          maxHeight: 800,
          compressFormat: ImageCompressFormat.jpg,
          compressQuality: 85,
          uiSettings: [
            AndroidUiSettings(
              toolbarTitle: 'Potong foto',
              toolbarColor: scheme.primary,
              toolbarWidgetColor: scheme.onPrimary,
              initAspectRatio: CropAspectRatioPreset.square,
              lockAspectRatio: true,
            ),
            if (mounted) WebUiSettings(context: context),
          ],
        );
        if (cropped == null || !mounted) return;
        file = XFile(cropped.path);
      }

      final bytes = await file.readAsBytes();
      if (bytes.length > _maxAvatarBytes) {
        if (mounted) {
          showSnack(context, 'Ukuran foto maksimal 2 MB. Pilih foto yang lebih kecil.');
        }
        return;
      }

      setState(() => _busyAvatar = true);
      final updated = await api.uploadAvatar(bytes);
      auth.updateUser(updated);
      if (mounted) showSnack(context, 'Foto profil diperbarui.');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busyAvatar = false);
    }
  }

  Future<void> _removeAvatar() async {
    final api = context.read<TeropApi>();
    final auth = context.read<AuthProvider>();

    final ok = await confirmDialog(
      context,
      title: 'Hapus foto',
      message: 'Foto profil akan dihapus dan diganti inisial nama Anda.',
      confirmLabel: 'Hapus',
    );
    if (!ok || !mounted) return;

    setState(() => _busyAvatar = true);
    try {
      auth.updateUser(await api.deleteAvatar());
      if (mounted) showSnack(context, 'Foto profil dihapus.');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busyAvatar = false);
    }
  }

  // ------------------------------------------------------ data akun & sandi

  Future<void> _saveProfile() async {
    if (!_profileKey.currentState!.validate()) return;
    final api = context.read<TeropApi>();
    final auth = context.read<AuthProvider>();

    setState(() => _savingProfile = true);
    try {
      final updated = await api.updateProfile(
        name: _name.text.trim(),
        about: _about.text.trim(),
      );
      auth.updateUser(updated);
      if (mounted) showSnack(context, 'Profil berhasil diperbarui.');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _changeEmail({bool haveCode = false}) async {
    final changed = await showChangeEmailDialog(context, haveCode: haveCode);
    if (!changed || !mounted) return;
    _email.text = context.read<AuthProvider>().user?.email ?? _email.text;
    showSnack(context, 'Email berhasil diganti.');
  }

  /// Cek kata sandi saat ini, lalu buka popup kata sandi baru.
  Future<void> _continuePassword() async {
    if (_checkingPassword || !_passwordKey.currentState!.validate()) return;
    final api = context.read<TeropApi>();
    final current = _current.text;

    setState(() => _checkingPassword = true);
    try {
      await api.checkPassword(current);
    } catch (e) {
      if (mounted) showError(context, e);
      return;
    } finally {
      if (mounted) setState(() => _checkingPassword = false);
    }
    if (!mounted) return;

    final changed = await showNewPasswordDialog(context, current: current);
    if (changed) _passwordChanged();
  }

  Future<void> _forgotPassword() async {
    final changed = await showForgotPasswordDialog(context);
    if (changed) _passwordChanged();
  }

  void _passwordChanged() {
    if (!mounted) return;
    _current.clear();
    showSnack(context, 'Kata sandi berhasil diperbarui.');
  }

  Future<void> _deleteAccount() async {
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);

    if (!await showDeleteAccountDialog(context)) return;
    await auth.accountDeleted();
    messenger.showSnackBar(
      const SnackBar(content: Text('Akun berhasil dihapus.')),
    );
  }

  // ------------------------------------------------------------- tampilan

  Widget _spinnerOr(String label, bool busy) => busy
      ? const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        )
      : Text(label);

  Widget _buildHeader(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      children: [
        const SizedBox(height: 8),
        Stack(
          clipBehavior: Clip.none,
          children: [
            Semantics(
              button: true,
              label: 'Ubah foto profil',
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _busyAvatar ? null : _changeAvatar,
                child: UserAvatar(
                  name: user?.name ?? '',
                  imageUrl: user?.avatarUrl,
                  radius: 56,
                ),
              ),
            ),
            if (_busyAvatar)
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0x73000000),
                  ),
                  child: Center(
                    child: SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              right: -4,
              bottom: -4,
              child: IconButton.filled(
                tooltip: 'Ubah foto',
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                onPressed: _busyAvatar ? null : _changeAvatar,
                icon: const Icon(Icons.photo_camera),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          user?.name ?? '',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          user?.email ?? '',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        Chip(
          avatar: Icon(
            (user?.isAdmin ?? false)
                ? Icons.admin_panel_settings_outlined
                : Icons.engineering_outlined,
            size: 18,
          ),
          label: Text((user?.isAdmin ?? false) ? 'Admin' : 'Pekerja'),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ContentWrap(
        maxWidth: 600,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildHeader(context),
            _Section(
              title: 'Informasi akun',
              icon: Icons.person_outline,
              child: Form(
                key: _profileKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _name,
                      textInputAction: TextInputAction.next,
                      decoration: fieldDecoration('Nama').copyWith(
                        prefixIcon: const Icon(Icons.badge_outlined),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Nama wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _about,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: fieldDecoration(
                        'Tentang saya (opsional)',
                        hint: 'Ceritakan sedikit tentang Anda',
                      ).copyWith(alignLabelWithHint: true),
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: _savingProfile ? null : _saveProfile,
                        child: _spinnerOr('Simpan', _savingProfile),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _Section(
              title: 'Email',
              icon: Icons.mail_outline,
              child: Column(
                children: [
                  TextFormField(
                    controller: _email,
                    readOnly: true,
                    decoration: fieldDecoration('Email').copyWith(
                      prefixIcon: const Icon(Icons.mail_outline),
                      suffixIcon: TextButton(
                        onPressed: _changeEmail,
                        child: const Text('Ubah'),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => _changeEmail(haveCode: true),
                      child: const Text('Sudah punya kode verifikasi?'),
                    ),
                  ),
                ],
              ),
            ),
            _Section(
              title: 'Ganti kata sandi',
              icon: Icons.lock_outline,
              child: Form(
                key: _passwordKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _current,
                      obscureText: _hidePasswords,
                      textInputAction: TextInputAction.done,
                      decoration: fieldDecoration('Kata sandi saat ini')
                          .copyWith(
                            suffixIcon: IconButton(
                              tooltip: _hidePasswords
                                  ? 'Tampilkan kata sandi'
                                  : 'Sembunyikan kata sandi',
                              icon: Icon(
                                _hidePasswords
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () => setState(
                                () => _hidePasswords = !_hidePasswords,
                              ),
                            ),
                          ),
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Wajib diisi' : null,
                      onFieldSubmitted: (_) => _continuePassword(),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _forgotPassword,
                        child: const Text('Lupa kata sandi?'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: _checkingPassword ? null : _continuePassword,
                        child: _spinnerOr('Lanjutkan', _checkingPassword),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _Section(
              title: 'Tentang aplikasi',
              icon: Icons.info_outline,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Terop · Fajar Mas Bungkal'),
                subtitle: FutureBuilder<PackageInfo>(
                  future: _packageInfo,
                  builder: (context, snap) {
                    final info = snap.data;
                    if (info == null) {
                      return Text(snap.hasError ? 'Versi tidak diketahui' : 'Memuat…');
                    }
                    return Text('Versi ${info.version} (${info.buildNumber})');
                  },
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _deleteAccount,
              style: OutlinedButton.styleFrom(
                foregroundColor: scheme.error,
                side: BorderSide(color: scheme.error),
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.delete_forever_outlined),
              label: const Text('Hapus akun'),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

/// Kartu berjudul untuk mengelompokkan isi halaman profil.
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}