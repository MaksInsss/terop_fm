import 'dart:async';

import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, LengthLimitingTextInputFormatter;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../services/terop_api.dart';
import '../../state/auth_provider.dart';
import 'common.dart' show errorText, fieldDecoration;

/// Dialog ganti email dengan verifikasi kode.
///
/// Langkah 1: isi email baru + kata sandi saat ini -> kode 6 angka dikirim
/// ke email baru. Langkah 2: masukkan kode -> email akun diganti.
/// Bila [haveCode] true, langsung ke langkah 2 (untuk pengguna yang sudah
/// menerima kode tetapi sempat menutup dialog).
///
/// Mengembalikan true bila email berhasil diganti.
Future<bool> showChangeEmailDialog(
  BuildContext context, {
  bool haveCode = false,
}) async {
  final changed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ChangeEmailDialog(startAtCode: haveCode),
  );
  return changed ?? false;
}

enum _Step { form, code }

class _ChangeEmailDialog extends StatefulWidget {
  const _ChangeEmailDialog({required this.startAtCode});

  final bool startAtCode;

  @override
  State<_ChangeEmailDialog> createState() => _ChangeEmailDialogState();
}

class _ChangeEmailDialogState extends State<_ChangeEmailDialog> {
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final _formKey = GlobalKey<FormState>();
  final _codeKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();

  late _Step _step = widget.startAtCode ? _Step.code : _Step.form;
  String? _targetEmail;
  bool _hidePassword = true;
  bool _busy = false;
  String? _error;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    setState(() => _cooldown = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cooldown <= 1) {
        t.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown--);
      }
    });
  }

  /// Minta server mengirim kode ke [email]. Dipakai kirim pertama dan kirim ulang.
  Future<void> _requestCode(String email, String password) async {
    if (_busy) return;
    final api = context.read<TeropApi>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await api.requestEmailChange(
        email: email,
        currentPassword: password,
      );
      if (!mounted) return;
      setState(() {
        _targetEmail = res.email;
        _step = _Step.code;
        _code.clear();
      });
      _startCooldown(res.resendIn);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() async {
    if (!_formKey.currentState!.validate()) return;
    await _requestCode(_email.text.trim(), _password.text);
  }

  Future<void> _resend() async {
    final email = _targetEmail;
    if (email == null || _password.text.isEmpty) {
      // Dialog dibuka dengan "sudah punya kode": minta data dulu.
      setState(() {
        _step = _Step.form;
        _error = null;
      });
      return;
    }
    await _requestCode(email, _password.text);
  }

  Future<void> _verify() async {
    if (_busy) return;
    if (!_codeKey.currentState!.validate()) return;
    final api = context.read<TeropApi>();
    final auth = context.read<AuthProvider>();

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await api.verifyEmailChange(_code.text.trim());
      auth.updateUser(user);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _errorBox(ColorScheme scheme) => _error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Semantics(
            liveRegion: true,
            child: Text(_error!, style: TextStyle(color: scheme.error)),
          ),
        );

  Widget _spinnerOr(String label) => _busy
      ? const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        )
      : Text(label);

  Widget _buildForm(ColorScheme scheme) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Kode verifikasi akan dikirim ke email baru. Email akun Anda '
            'baru berganti setelah kode dimasukkan dengan benar.',
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _email,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: fieldDecoration('Email baru').copyWith(
              prefixIcon: const Icon(Icons.mail_outline),
            ),
            validator: (v) => (v == null || !_emailPattern.hasMatch(v.trim()))
                ? 'Masukkan email yang valid'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _password,
            obscureText: _hidePassword,
            textInputAction: TextInputAction.done,
            decoration: fieldDecoration('Kata sandi saat ini').copyWith(
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _hidePassword
                    ? 'Tampilkan kata sandi'
                    : 'Sembunyikan kata sandi',
                icon: Icon(
                  _hidePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _hidePassword = !_hidePassword),
              ),
            ),
            validator: (v) =>
                (v == null || v.isEmpty) ? 'Kata sandi wajib diisi' : null,
            onFieldSubmitted: (_) => _sendCode(),
          ),
          _errorBox(scheme),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _step = _Step.code;
                    _error = null;
                  }),
            child: const Text('Sudah punya kode?'),
          ),
        ],
      ),
    );
  }

  Widget _buildCode(ColorScheme scheme) {
    final target = _targetEmail;
    return Form(
      key: _codeKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            target != null
                ? 'Kami mengirim kode 6 angka ke $target. Masukkan kode itu '
                      'di bawah. Jika tidak terlihat, cek folder spam.'
                : 'Masukkan kode 6 angka yang dikirim ke email baru Anda.',
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _code,
            autofocus: true,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            textAlign: TextAlign.center,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            style: const TextStyle(
              fontSize: 24,
              letterSpacing: 8,
              fontWeight: FontWeight.w700,
            ),
            decoration: fieldDecoration('Kode verifikasi'),
            validator: (v) =>
                (v == null || v.length != 6) ? 'Masukkan 6 angka' : null,
            onFieldSubmitted: (_) => _verify(),
          ),
          _errorBox(scheme),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            children: [
              TextButton(
                onPressed: (_busy || _cooldown > 0) ? null : _resend,
                child: Text(
                  _cooldown > 0
                      ? 'Kirim ulang ($_cooldown dtk)'
                      : 'Kirim ulang kode',
                ),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _step = _Step.form;
                        _error = null;
                      }),
                child: const Text('Ganti email tujuan'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final onForm = _step == _Step.form;

    return AlertDialog(
      title: Text(onForm ? 'Ubah email' : 'Verifikasi email baru'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: onForm ? _buildForm(scheme) : _buildCode(scheme),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _busy ? null : (onForm ? _sendCode : _verify),
          child: _spinnerOr(onForm ? 'Kirim kode' : 'Verifikasi'),
        ),
      ],
    );
  }
}
