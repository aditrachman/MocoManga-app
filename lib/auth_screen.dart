import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'services/auth_service.dart';
import 'theme.dart';
import 'widgets/manga_ui.dart';

/// Halaman masuk / daftar bergaya sampul majalah manga editorial.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _registering = false;
  bool _busy = false;
  bool _obscure = true;
  String? _inlineError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _inlineError = 'Email dan kata sandi wajib diisi.');
      return;
    }
    setState(() {
      _busy = true;
      _inlineError = null;
    });
    try {
      if (_registering) {
        await AuthService.register(email, password);
      } else {
        await AuthService.signIn(email, password);
      }
      // authStateChanges / watchEmail di main.dart memindahkan ke Home.
    } on FirebaseAuthException catch (e) {
      _showError(
        AuthService.friendlyErrorMessage(e.code, registering: _registering),
      );
    } on AuthRestException catch (e) {
      _showError(
        AuthService.friendlyErrorMessage(e.code, registering: _registering),
      );
    } catch (_) {
      _showError('Terjadi kesalahan jaringan. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    setState(() => _inlineError = msg);
  }

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    final isWide = MediaQuery.sizeOf(context).width >= 820;

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 40 : 20,
                  vertical: 28,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: isWide ? 920 : 440),
                  child: isWide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Expanded(flex: 11, child: _EditorialCover()),
                            const SizedBox(width: 32),
                            Expanded(
                              flex: 10,
                              child: _AuthFormCard(
                                emailController: _email,
                                passwordController: _password,
                                registering: _registering,
                                busy: _busy,
                                obscure: _obscure,
                                inlineError: _inlineError,
                                onToggleMode: (reg) => setState(() {
                                  _registering = reg;
                                  _inlineError = null;
                                }),
                                onToggleObscure: () =>
                                    setState(() => _obscure = !_obscure),
                                onSubmit: _submit,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _CompactMasthead(),
                            const SizedBox(height: 20),
                            _AuthFormCard(
                              emailController: _email,
                              passwordController: _password,
                              registering: _registering,
                              busy: _busy,
                              obscure: _obscure,
                              inlineError: _inlineError,
                              onToggleMode: (reg) => setState(() {
                                _registering = reg;
                                _inlineError = null;
                              }),
                              onToggleObscure: () =>
                                  setState(() => _obscure = !_obscure),
                              onSubmit: _submit,
                            ),
                          ],
                        ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 12,
              child: Container(
                decoration: BoxDecoration(
                  color: p.paperAlt,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: p.border, width: 1.5),
                ),
                child: const ThemeToggleButton(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Panel kiri layar lebar: tampil seperti sampul volume tankobon.
class _EditorialCover extends StatelessWidget {
  const _EditorialCover();

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return InkPanel(
      color: p.paperAlt,
      borderWidth: 2,
      shadowOffset: const Offset(6, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: p.ink,
              border: Border(bottom: BorderSide(color: p.border, width: 2)),
            ),
            child: Row(
              children: [
                Text(
                  'EDISI DIGITAL',
                  style: TextStyle(
                    fontFamily: 'RocknRollOne',
                    fontSize: 12,
                    letterSpacing: 1,
                    color: p.paper,
                  ),
                ),
                const Spacer(),
                const StampBadge(label: 'VOL. 01', accent: true),
              ],
            ),
          ),
          HalftoneBackground(
            gap: 15,
            radius: 2.8,
            fadeRight: true,
            dotColor: p.accent.withValues(alpha: p.isDark ? 0.35 : 0.28),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(26, 36, 26, 34),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 6,
                    color: p.accent,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'MOCOMANGA',
                    style: TextStyle(
                      fontFamily: 'RocknRollOne',
                      fontSize: 40,
                      height: 1.05,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Baca manga dari katalog pilihan tanpa distraksi. '
                    'Simpan halaman terakhir secara otomatis dan lanjutkan kapan saja.',
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.55,
                      color: p.muted,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: const [
                      StampBadge(label: 'MODE GESER & GULIR'),
                      StampBadge(label: 'KERTAS & MALAM'),
                      StampBadge(label: 'PROGRESS OTOMATIS'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Header ringkas di layar mobile agar form tetap langsung terlihat.
class _CompactMasthead extends StatelessWidget {
  const _CompactMasthead();

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return InkPanel(
      color: p.paperAlt,
      shadowOffset: const Offset(4, 4),
      child: HalftoneBackground(
        gap: 14,
        radius: 2.4,
        fadeRight: true,
        dotColor: p.accent.withValues(alpha: p.isDark ? 0.32 : 0.24),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const StampBadge(label: 'VOL. 01', accent: true),
                  const SizedBox(width: 8),
                  Text(
                    'PEMBACA MANGA',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: p.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'MOCOMANGA',
                style: TextStyle(
                  fontFamily: 'RocknRollOne',
                  fontSize: 32,
                  height: 1,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Baca manga favorit dengan tampilan kertas cetak & mode malam.',
                style: TextStyle(fontSize: 13, height: 1.4, color: p.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuthFormCard extends StatelessWidget {
  const _AuthFormCard({
    required this.emailController,
    required this.passwordController,
    required this.registering,
    required this.busy,
    required this.obscure,
    required this.inlineError,
    required this.onToggleMode,
    required this.onToggleObscure,
    required this.onSubmit,
  });

  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool registering;
  final bool busy;
  final bool obscure;
  final String? inlineError;
  final ValueChanged<bool> onToggleMode;
  final VoidCallback onToggleObscure;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return InkPanel(
      color: p.paper,
      borderWidth: 2,
      shadowOffset: const Offset(4, 4),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Segmented switcher Masuk / Daftar
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: p.paperAlt,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: p.border, width: 1.5),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _ModeTab(
                    label: 'MASUK',
                    active: !registering,
                    enabled: !busy,
                    onTap: () => onToggleMode(false),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _ModeTab(
                    label: 'DAFTAR',
                    active: registering,
                    enabled: !busy,
                    onTap: () => onToggleMode(true),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            registering ? 'Buat akun pembaca baru' : 'Masuk ke rak bacamu',
            style: TextStyle(
              fontFamily: 'RocknRollOne',
              fontSize: 18,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            registering
                ? 'Gunakan email aktif dan kata sandi minimal 6 karakter.'
                : 'Masukkan email dan kata sandi akun Mocomanga.',
            style: TextStyle(fontSize: 13, color: p.muted),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Email',
              hintText: 'nama@email.com',
              prefixIcon: Icon(Icons.alternate_email),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: passwordController,
            obscureText: obscure,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => busy ? null : onSubmit(),
            decoration: InputDecoration(
              labelText: 'Kata Sandi',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: obscure ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
                onPressed: onToggleObscure,
                icon: Icon(
                  obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                ),
              ),
            ),
          ),
          if (inlineError != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: p.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: p.accentDark, width: 1.5),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, size: 18, color: p.accentDark),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      inlineError!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: p.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: busy ? null : onSubmit,
            style: ElevatedButton.styleFrom(
              backgroundColor: p.accent,
              foregroundColor: p.onAccent,
              side: BorderSide(color: p.border, width: 1.5),
            ),
            child: busy
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: p.onAccent,
                    ),
                  )
                : Text(registering ? 'BUAT AKUN' : 'MASUK SEKARANG'),
          ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.active,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool active;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return Material(
      color: active ? p.ink : Colors.transparent,
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          height: 44,
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'RocknRollOne',
              fontSize: 13,
              color: active ? p.paper : p.muted,
            ),
          ),
        ),
      ),
    );
  }
}
