import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'theme.dart';
import 'auth_screen.dart';
import 'home_screen.dart';
import 'services/auth_service.dart';
import 'widgets/manga_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeController.instance.load();
  try {
    await AuthService.init();
    runApp(const MocomangaApp());
  } catch (e) {
    // Tampilkan pesan jelas, bukan layar blank.
    runApp(_FirebaseConfigError(error: '$e'));
  }
}

class MocomangaApp extends StatelessWidget {
  const MocomangaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance,
      builder: (context, mode, _) {
        return MaterialApp(
          title: 'Mocomanga',
          debugShowCheckedModeBanner: false,
          theme: MangaTheme.light,
          darkTheme: MangaTheme.dark,
          themeMode: mode,
          // Stream auth menentukan halaman: belum login -> Auth, sudah -> Home.
          home: StreamBuilder<String?>(
            stream: AuthService.watchEmail(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const _SplashLoadingScreen();
              }
              return snapshot.data != null
                  ? const HomeScreen()
                  : const AuthScreen();
            },
          ),
        );
      },
    );
  }
}

class _SplashLoadingScreen extends StatelessWidget {
  const _SplashLoadingScreen();

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: p.ink,
                borderRadius: BorderRadius.circular(6),
                boxShadow: [
                  BoxShadow(color: p.accent, offset: const Offset(4, 4)),
                ],
              ),
              alignment: Alignment.center,
              child: Text(
                'M',
                style: TextStyle(
                  fontFamily: 'RocknRollOne',
                  fontSize: 28,
                  color: p.paper,
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: p.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Layar bantuan kalau Firebase gagal dimuat (misal config belum terpasang).
class _FirebaseConfigError extends StatelessWidget {
  const _FirebaseConfigError({required this.error});

  final String error;

  @override
  Widget build(BuildContext context) {
    final steps = kIsWeb
        ? 'Firebase Console -> Project settings -> Your apps -> ikon Web,\n'
            'daftarkan app, lalu salin firebaseConfig ke lib/firebase_options.dart.'
        : defaultTargetPlatform == TargetPlatform.android
            ? 'Periksa android/app/google-services.json dan plugin Google Services.'
            : 'Periksa konfigurasi Firebase di lib/firebase_options.dart '
                'dan koneksi internet Anda.';
    return MaterialApp(
      theme: MangaTheme.light,
      darkTheme: MangaTheme.dark,
      themeMode: ThemeController.instance.value,
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Builder(
                  builder: (ctx) {
                    final p = MangaPalette.of(ctx);
                    return InkPanel(
                      color: p.paperAlt,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const StampBadge(label: 'KONFIGURASI', accent: true),
                          const SizedBox(height: 12),
                          Text(
                            'FIREBASE BELUM SIAP',
                            style: TextStyle(
                              fontFamily: 'RocknRollOne',
                              fontSize: 24,
                              color: p.ink,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            steps,
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.5,
                              color: p.ink,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Detail error:',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: p.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SelectableText(
                            error,
                            style: TextStyle(fontSize: 12, color: p.muted),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
