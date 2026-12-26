import 'package:flutter/services.dart' show TextInput;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../state/auth_provider.dart';
import '../widgets/common.dart' show errorText;

/// Warna khusus halaman login, diambil dari logo Fajar Mas Bungkal.
/// Ganti di sini bila ingin mengubah nuansa warna.
class _Brand {
  _Brand._();

  static const ink = Color(0xFF0B0B0B); // hitam logo
  static const inkLift = Color(0xFF1D1D1F); // ujung gradasi panel gelap
  static const orangeLight = Color(0xFFFF8F3A); // gradasi latar (atas)
  static const orangeDeep = Color(0xFFFF6F12); // gradasi latar (bawah)
  static const cardTop = Color(0xFFFF9A4D); // kartu form (atas)
  static const cardBottom = Color(0xFFFF8A36); // kartu form (bawah)
  static const inkSoft = Color(0xCC0B0B0B);
  static const inkFaint = Color(0x990B0B0B);
  static const danger = Color(0xFF8C1D18);
  static const okGreen = Color(0xFF1B7A3A);
  static const hint = Color(0xFF7A7A7A);
  static const shadow = Color(0x33000000);

  static const logoAsset = 'assets/images/logo_fajar_mas.png';
  static const tagline =
      'Aplikasi pencatatan nota sewa terop, produk, pekerja, dan upah.';

  static const orangeGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [orangeLight, orangeDeep],
  );
  static const inkGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [ink, inkLift],
  );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _hidePassword = true;
  bool _remember = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // Cegah kirim ganda (mis. tombol Enter ditekan berulang saat loading).
    if (_loading) return;
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await auth.login(_email.text, _password.text, remember: _remember);
      // Berhasil: AuthGate otomatis berpindah layar.
      TextInput.finishAutofillContext(shouldSave: true);
    } catch (e) {
      TextInput.finishAutofillContext(shouldSave: false);
      if (!mounted) return;
      setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ---------------------------------------------------------------- tema

  ThemeData _theme() {
    final scheme = ColorScheme.fromSeed(seedColor: _Brand.orangeDeep).copyWith(
      primary: _Brand.ink,
      onPrimary: Colors.white,
      onSurface: _Brand.ink,
      onSurfaceVariant: _Brand.ink,
      error: _Brand.danger,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: _Brand.ink,
        selectionHandleColor: _Brand.ink,
      ),
    );
  }

  InputDecoration _input({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      filled: true,
      fillColor: Colors.white,
      hintText: hint,
      hintStyle: const TextStyle(color: _Brand.hint),
      prefixIcon: Icon(icon, color: _Brand.inkFaint, size: 20),
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: border(Colors.transparent, 0),
      enabledBorder: border(Colors.transparent, 0),
      focusedBorder: border(_Brand.ink, 1.6),
      errorBorder: border(_Brand.danger, 1.6),
      focusedErrorBorder: border(_Brand.danger, 1.6),
      errorStyle: const TextStyle(
        color: _Brand.ink,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _labeled(String label, Widget field) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 8),
        child: Text(
          label,
          style: const TextStyle(
            color: _Brand.ink,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ),
      field,
    ],
  );

  // ------------------------------------------------------------- tata letak

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _theme(),
      child: Scaffold(
        backgroundColor: _Brand.orangeDeep,
        body: LayoutBuilder(
          builder: (context, c) =>
              c.maxWidth >= 840 ? _buildWide(context) : _buildNarrow(context),
        ),
      ),
    );
  }

  /// Tablet / desktop / web: panel gelap di kiri, form di kanan.
  Widget _buildWide(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Row(
          children: [
            Expanded(
              flex: 5,
              child: DecoratedBox(
                decoration: const BoxDecoration(gradient: _Brand.inkGradient),
                child: const SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(40),
                      child: _Reveal(child: _BrandBlock(wide: true)),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 6,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: _Brand.orangeGradient,
                ),
                child: SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(32),
                      child: _Reveal(
                        delay: const Duration(milliseconds: 120),
                        child: _buildCard(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        // Bintang runcing di pertemuan kedua panel.
        const Positioned.fill(
          child: IgnorePointer(
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FractionalTranslation(
                      translation: Offset(0.5, 0),
                      child: _Star(size: 72),
                    ),
                  ),
                ),
                Expanded(flex: 6, child: SizedBox()),
              ],
            ),
          ),
        ),
        const Positioned(
          top: -44,
          right: -44,
          child: IgnorePointer(child: _Star(size: 110)),
        ),
      ],
    );
  }

  /// HP: kepala gelap berisi logo, form di bawahnya.
  Widget _buildNarrow(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: _Brand.orangeGradient),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: _Brand.inkGradient,
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(32),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _Brand.shadow,
                        blurRadius: 24,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(24, 24, 24, 40),
                      child: _Reveal(child: _BrandBlock(wide: false)),
                    ),
                  ),
                ),
                const Positioned(
                  bottom: -20,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(child: Center(child: _Star(size: 40))),
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 40, 20, 24 + bottomInset),
              child: Center(
                child: _Reveal(
                  delay: const Duration(milliseconds: 120),
                  child: _buildCard(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------- kartu form

  Widget _buildCard(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final fade = reduceMotion ? Duration.zero : const Duration(milliseconds: 220);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_Brand.cardTop, _Brand.cardBottom],
          ),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0x33FFFFFF)),
          boxShadow: const [
            BoxShadow(
              color: _Brand.shadow,
              blurRadius: 36,
              offset: Offset(0, 16),
            ),
          ],
        ),
        child: AutofillGroup(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Selamat datang',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _Brand.ink,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Masuk ke akun Anda untuk melanjutkan',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _Brand.inkSoft, height: 1.3),
                ),
                const SizedBox(height: 26),
                _labeled(
                  'Email',
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _email,
                    builder: (context, value, _) => TextFormField(
                      controller: _email,
                      focusNode: _emailFocus,
                      readOnly: _loading,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [
                        AutofillHints.username,
                        AutofillHints.email,
                      ],
                      decoration: _input(
                        hint: 'nama@email.com',
                        icon: Icons.mail_outline,
                        suffix: _emailPattern.hasMatch(value.text.trim())
                            ? const Icon(
                                Icons.check_circle,
                                color: _Brand.okGreen,
                                semanticLabel: 'Email valid',
                              )
                            : null,
                      ),
                      validator: (v) =>
                          (v == null || !_emailPattern.hasMatch(v.trim()))
                          ? 'Masukkan email yang valid'
                          : null,
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                _labeled(
                  'Kata sandi',
                  TextFormField(
                    controller: _password,
                    focusNode: _passwordFocus,
                    readOnly: _loading,
                    obscureText: _hidePassword,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    decoration: _input(
                      hint: 'Masukkan kata sandi',
                      icon: Icons.lock_outline,
                      suffix: IconButton(
                        tooltip: _hidePassword
                            ? 'Tampilkan kata sandi'
                            : 'Sembunyikan kata sandi',
                        icon: Icon(
                          _hidePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: _Brand.inkFaint,
                        ),
                        onPressed: () =>
                            setState(() => _hidePassword = !_hidePassword),
                      ),
                    ),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Kata sandi wajib diisi'
                        : null,
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    onFieldSubmitted: (_) => _submit(),
                  ),
                ),
                const SizedBox(height: 6),
                CheckboxListTile(
                  value: _remember,
                  onChanged: _loading
                      ? null
                      : (v) => setState(() => _remember = v ?? true),
                  title: const Text(
                    'Ingat saya di perangkat ini',
                    style: TextStyle(fontSize: 14),
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeColor: _Brand.ink,
                  checkColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                // Pesan error muncul/menghilang dengan transisi halus.
                AnimatedSize(
                  duration: fade,
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: AnimatedSwitcher(
                    duration: fade,
                    child: _error == null
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            key: ValueKey(_error),
                            padding: const EdgeInsets.only(top: 8),
                            child: Semantics(
                              liveRegion: true,
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.error_outline,
                                      color: _Brand.danger,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _error!,
                                        style: const TextStyle(
                                          color: _Brand.danger,
                                          fontWeight: FontWeight.w600,
                                          height: 1.3,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 18),
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [
                      BoxShadow(
                        color: _Brand.shadow,
                        blurRadius: 14,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: FilledButton(
                    onPressed: _loading ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: _Brand.ink,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: _Brand.ink,
                      disabledForegroundColor: Colors.white70,
                      minimumSize: const Size.fromHeight(54),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: AnimatedSwitcher(
                      duration: fade,
                      child: _loading
                          ? const SizedBox(
                              key: ValueKey('loading'),
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'MASUK',
                              key: ValueKey('label'),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Animasi masuk: memudar sambil naik sedikit. Dilewati bila pengguna
/// mematikan animasi di pengaturan perangkat.
class _Reveal extends StatelessWidget {
  const _Reveal({required this.child, this.delay = Duration.zero});

  final Widget child;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final total = const Duration(milliseconds: 550) + delay;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 18), child: child),
      ),
    );
  }
}

/// Sapaan + logo (+ deskripsi di layar lebar) pada panel gelap.
class _BrandBlock extends StatelessWidget {
  const _BrandBlock({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final greetSize = wide ? 30.0 : 20.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Halo,',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white70,
            fontSize: greetSize,
            fontWeight: FontWeight.w300,
          ),
        ),
        Text(
          'selamat datang di',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: greetSize,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        SizedBox(height: wide ? 32 : 18),
        Container(
          constraints: BoxConstraints(maxWidth: wide ? 340 : 240),
          padding: EdgeInsets.all(wide ? 16 : 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 28,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Image.asset(
            _Brand.logoAsset,
            semanticLabel: 'Logo Fajar Mas Bungkal',
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'FAJAR MAS BUNGKAL',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _Brand.orangeDeep,
                  fontWeight: FontWeight.w900,
                  fontSize: 22,
                ),
              ),
            ),
          ),
        ),
        if (wide) ...[
          const SizedBox(height: 28),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: const Text(
              _Brand.tagline,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white60, height: 1.6),
            ),
          ),
        ],
      ],
    );
  }
}

/// Hiasan bintang runcing empat sudut (seperti pada desain acuan).
class _Star extends StatelessWidget {
  const _Star({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: const _StarPainter(),
    ),
  );
}

class _StarPainter extends CustomPainter {
  const _StarPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = _Brand.ink);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}