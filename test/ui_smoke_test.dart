import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mocomanga/auth_screen.dart';
import 'package:mocomanga/models/manga.dart';
import 'package:mocomanga/reader_screen.dart';
import 'package:mocomanga/theme.dart';
import 'package:mocomanga/widgets/manga_ui.dart';

Widget _wrapWithApp(Widget child, {Size size = const Size(390, 844)}) {
  return ValueListenableBuilder<ThemeMode>(
    valueListenable: ThemeController.instance,
    builder: (context, mode, _) {
      return MaterialApp(
        theme: MangaTheme.light,
        darkTheme: MangaTheme.dark,
        themeMode: mode,
        home: MediaQuery(
          data: MediaQueryData(size: size),
          child: child,
        ),
      );
    },
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('AuthScreen: toggle Masuk/Daftar, validasi kosong, dan toggle tema',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(_wrapWithApp(const AuthScreen()));
    await tester.pumpAndSettle();

    expect(find.text('MOCOMANGA'), findsOneWidget);
    expect(find.text('MASUK SEKARANG'), findsOneWidget);

    // Submit kosong menampilkan pesan validasi inline.
    await tester.tap(find.text('MASUK SEKARANG'));
    await tester.pump();
    expect(find.text('Email dan kata sandi wajib diisi.'), findsOneWidget);

    // Pindah ke tab Daftar.
    await tester.tap(find.text('DAFTAR'));
    await tester.pumpAndSettle();
    expect(find.text('BUAT AKUN'), findsOneWidget);

    // Toggle tema terang <-> gelap.
    final wasDark = ThemeController.instance.isDark;
    await tester.tap(find.byType(ThemeToggleButton));
    await tester.pumpAndSettle();
    expect(ThemeController.instance.isDark, isNot(wasDark));

    // Kembalikan ke light untuk tes berikutnya.
    if (ThemeController.instance.isDark) {
      await ThemeController.instance.toggle();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('AuthScreen: tata letak layar lebar tidak overflow',
      (tester) async {
    tester.view.physicalSize = const Size(1100, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _wrapWithApp(const AuthScreen(), size: const Size(1100, 760)),
    );
    await tester.pumpAndSettle();

    expect(find.text('EDISI DIGITAL'), findsOneWidget);
    expect(find.text('MOCOMANGA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ReaderScreen: state bab kosong dan toggle mode baca',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const emptyManga = MangaItem(
      id: 'm1',
      title: 'Manga Uji',
      author: 'Pengarang',
      genres: 'Action',
      synopsis: 'Sinopsis uji',
      coverUrl: '',
      chapters: [Chapter(number: 1, images: [])],
    );

    await tester.pumpWidget(
      _wrapWithApp(const ReaderScreen(manga: emptyManga, chapter: 1)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bab ini belum memiliki gambar'), findsOneWidget);
    expect(find.text('Geser'), findsOneWidget);

    await tester.tap(find.text('Geser'));
    await tester.pumpAndSettle();
    expect(find.text('Gulir'), findsOneWidget);
  });
}
