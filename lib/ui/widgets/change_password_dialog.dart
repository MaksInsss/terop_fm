import 'dart:async';

import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, LengthLimitingTextInputFormatter;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../services/terop_api.dart';
import 'common.dart' show errorText, fieldDecoration;

/// Popup kata sandi baru, dipakai setelah kata sandi saat ini terbukti benar.
/// Mengembalikan true bila kata sandi berhasil diganti.
Future<bool> showNewPasswordDialog(
  BuildContext context, {
  required String current,
}) => _show(context, current);

/// Popup lupa kata sandi: kirim kode, verifikasi kode, baru isi kata sandi baru.
Future<bool> showForgotPasswordDialog(BuildContext context) =>
    _show(context, null);

Future<bool> _show(BuildContext context, String? current) async {
  final changed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PasswordDialog(current: current),
  );
  return changed ?? false;
}

/// Langkah popup. Ganti kata sandi biasa langsung ke [password].
enum _Step { askCode, code, password }

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.current});

  /// Null berarti mode lupa kata sandi.
  final String? current;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _codeKey = GlobalKey<FormState>();
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();

  bool _hide = true;
  bool _busy = false;
  late _Step _step = widget.current == null ? _Step.askCode : _Step.password;
  String? _email;
  String? _error;
  int _cooldown = 0;
  Timer? _timer;

  bool get _forgot => widget.current == null;

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() => _run(() async {
    final res = await context.read<TeropApi>().requestPasswordCode();
    if (!mounted) return;
    _timer?.cancel();
    setState(() {
      _step = _Step.code;
      _code.clear();
      _email = res.email;
      _cooldown = res.resendIn;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_cooldown <= 1) t.cancel();
      setState(() => _cooldown = _cooldown > 0 ? _cooldown - 1 : 0);
    });
  });

  void _goTo(_Step step) => setState(() {
    _step = step;
    _error = null;
  });

  Future<void> _verifyCode() async {
    if (!_codeKey.currentState!.validate()) return;
    await _run(() async {
      await context.read<TeropApi>().verifyPasswordCode(_code.text);
      if (mounted) _goTo(_Step.password);
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    await _run(() async {
      final api = context.read<TeropApi>();
      final current = widget.current;
      if (current == null) {
        await api.resetPassword(
          code: _code.text,
          password: _new.text,
          confirmation: _confirm.text,
        );
      } else {
        await api.updatePassword(
          current: current,
          password: _new.text,
          confirmation: _confirm.text,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    });
  }

  Widget _buildAskCode() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Kami akan mengirim kode 6 angka ke email akun Anda.'),
      const SizedBox(height: 8),
      TextButton(
        onPressed: _busy ? null : () => _goTo(_Step.code),
        child: const Text('Sudah punya kode?'),
      ),
    ],
  );

  Widget _buildCode() => Form(
    key: _codeKey,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _email != null
              ? 'Kode dikirim ke $_email. Jika tidak terlihat, cek folder spam.'
              : 'Masukkan kode 6 angka dari email Anda.',
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _code,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          decoration: fieldDecoration('Kode verifikasi'),
          validator: (v) =>
              (v == null || v.length != 6) ? 'Masukkan 6 angka' : null,
          onFieldSubmitted: (_) => _verifyCode(),
        ),
        TextButton(
          onPressed: (_busy || _cooldown > 0) ? null : _sendCode,
          child: Text(
            _cooldown > 0
                ? 'Kirim ulang ($_cooldown dtk)'
                : 'Kirim ulang kode',
          ),
        ),
      ],
    ),
  );

  Widget _buildForm() => Form(
    key: _formKey,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: _new,
          autofocus: !_forgot,
          obscureText: _hide,
          textInputAction: TextInputAction.next,
          decoration: fieldDecoration('Kata sandi baru').copyWith(
            suffixIcon: IconButton(
              tooltip: _hide ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
              icon: Icon(
                _hide
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              onPressed: () => setState(() => _hide = !_hide),
            ),
          ),
          validator: (v) =>
              (v == null || v.length < 8) ? 'Minimal 8 karakter' : null,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _confirm,
          obscureText: _hide,
          textInputAction: TextInputAction.done,
          decoration: fieldDecoration('Ulangi kata sandi baru'),
          validator: (v) => v != _new.text ? 'Kata sandi tidak sama' : null,
          onFieldSubmitted: (_) => _save(),
        ),
        // Bila kode kedaluwarsa di langkah ini, pengguna bisa kembali.
        if (_forgot)
          TextButton(
            onPressed: _busy ? null : () => _goTo(_Step.code),
            child: const Text('Kembali ke kode'),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(switch (_step) {
        _Step.askCode => 'Lupa kata sandi',
        _Step.code => 'Konfirmasi kode',
        _Step.password => 'Kata sandi baru',
      }),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              switch (_step) {
                _Step.askCode => _buildAskCode(),
                _Step.code => _buildCode(),
                _Step.password => _buildForm(),
              },
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _busy
              ? null
              : switch (_step) {
                  _Step.askCode => _sendCode,
                  _Step.code => _verifyCode,
                  _Step.password => _save,
                },
          child: _busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(switch (_step) {
                  _Step.askCode => 'Kirim kode',
                  _Step.code => 'Verifikasi',
                  _Step.password => 'Simpan',
                }),
        ),
      ],
    );
  }
}