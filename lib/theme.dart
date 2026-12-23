import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Palet warna Mocomanga: identitas kertas cetak manga & tinta hitam di mode terang,
/// serta edisi malam (charcoal ink) di mode gelap.
@immutable
class MangaPalette extends ThemeExtension<MangaPalette> {
  const MangaPalette({
    required this.paper,
    required this.paperAlt,
    required this.screen,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.accentDark,
    required this.onAccent,
    required this.border,
    required this.shadow,
    required this.isDark,
  });

  final Color paper;
  final Color paperAlt;
  final Color screen;
  final Color ink;
  final Color muted;
  final Color accent;
  final Color accentDark;
  final Color onAccent;
  final Color border;
  final Color shadow;
  final bool isDark;

  static const light = MangaPalette(
    paper: Color(0xFFFBF7F0),
    paperAlt: Color(0xFFF1E9DC),
    screen: Color(0xFFE7DFD2),
    ink: Color(0xFF171513),
    muted: Color(0xFF635B52),
    accent: Color(0xFFDF3A25),
    accentDark: Color(0xFFB32917),
    onAccent: Color(0xFFFBF7F0),
    border: Color(0xFF171513),
    shadow: Color(0xFF171513),
    isDark: false,
  );

  static const dark = MangaPalette(
    paper: Color(0xFF141312),
    paperAlt: Color(0xFF1F1D1A),
    screen: Color(0xFF2B2723),
    ink: Color(0xFFF4EFE6),
    muted: Color(0xFFADA397),
    accent: Color(0xFFFF5A43),
    accentDark: Color(0xFFDF3A25),
    onAccent: Color(0xFF141312),
    border: Color(0xFF3E3933),
    shadow: Color(0xFF070606),
    isDark: true,
  );

  static MangaPalette of(BuildContext context) {
    return Theme.of(context).extension<MangaPalette>() ?? light;
  }

  @override
  MangaPalette copyWith({
    Color? paper,
    Color? paperAlt,
    Color? screen,
    Color? ink,
    Color? muted,
    Color? accent,
    Color? accentDark,
    Color? onAccent,
    Color? border,
    Color? shadow,
    bool? isDark,
  }) {
    return MangaPalette(
      paper: paper ?? this.paper,
      paperAlt: paperAlt ?? this.paperAlt,
      screen: screen ?? this.screen,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      accent: accent ?? this.accent,
      accentDark: accentDark ?? this.accentDark,
      onAccent: onAccent ?? this.onAccent,
      border: border ?? this.border,
      shadow: shadow ?? this.shadow,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  MangaPalette lerp(ThemeExtension<MangaPalette>? other, double t) {
    if (other is! MangaPalette) return this;
    return MangaPalette(
      paper: Color.lerp(paper, other.paper, t) ?? paper,
      paperAlt: Color.lerp(paperAlt, other.paperAlt, t) ?? paperAlt,
      screen: Color.lerp(screen, other.screen, t) ?? screen,
      ink: Color.lerp(ink, other.ink, t) ?? ink,
      muted: Color.lerp(muted, other.muted, t) ?? muted,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      accentDark: Color.lerp(accentDark, other.accentDark, t) ?? accentDark,
      onAccent: Color.lerp(onAccent, other.onAccent, t) ?? onAccent,
      border: Color.lerp(border, other.border, t) ?? border,
      shadow: Color.lerp(shadow, other.shadow, t) ?? shadow,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

/// Alias warna default (light) untuk kompatibilitas konstanta statis.
class MangaColors {
  static const ink = Color(0xFF171513);
  static const paper = Color(0xFFFBF7F0);
  static const paperDark = Color(0xFFF1E9DC);
  static const screen = Color(0xFFE7DFD2);
  static const accent = Color(0xFFDF3A25);
  static const accentDark = Color(0xFFB32917);
  static const gray = Color(0xFF635B52);
}

/// Pengatur mode tema (terang/gelap) yang tersimpan di perangkat.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController._() : super(ThemeMode.light);

  static const _prefKey = 'mocomanga_theme_mode_v1';
  static final instance = ThemeController._();

  bool get isDark => value == ThemeMode.dark;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      if (saved == 'dark') {
        value = ThemeMode.dark;
      } else if (saved == 'light') {
        value = ThemeMode.light;
      }
    } catch (_) {
      // Abaikan jika penyimpanan lokal belum siap.
    }
  }

  Future<void> toggle() async {
    final next = isDark ? ThemeMode.light : ThemeMode.dark;
    value = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, next == ThemeMode.dark ? 'dark' : 'light');
    } catch (_) {
      // Tetap ubah di memori meski gagal menulis prefs.
    }
  }
}

class MangaTheme {
  static ThemeData get light => _build(MangaPalette.light, Brightness.light);
  static ThemeData get dark => _build(MangaPalette.dark, Brightness.dark);

  static ThemeData _build(MangaPalette p, Brightness brightness) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: p.ink,
        onPrimary: p.paper,
        secondary: p.accent,
        onSecondary: p.onAccent,
        error: p.accentDark,
        onError: p.paper,
        surface: p.paper,
        onSurface: p.ink,
      ),
      scaffoldBackgroundColor: p.paper,
      fontFamily: 'Noto Sans',
      extensions: [p],
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(bodyColor: p.ink, displayColor: p.ink),
      appBarTheme: AppBarTheme(
        backgroundColor: p.paper,
        foregroundColor: p.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: 'RocknRollOne',
          fontSize: 20,
          color: p.ink,
        ),
      ),
      dividerTheme: DividerThemeData(color: p.border, thickness: 1.5),
      dialogTheme: DialogThemeData(
        backgroundColor: p.paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: p.border, width: 2),
        ),
        titleTextStyle: TextStyle(
          fontFamily: 'RocknRollOne',
          fontSize: 18,
          color: p.ink,
        ),
        contentTextStyle: TextStyle(fontSize: 14, color: p.ink, height: 1.45),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.paperAlt,
        hintStyle: TextStyle(color: p.muted),
        labelStyle: TextStyle(color: p.muted, fontWeight: FontWeight.w600),
        floatingLabelStyle: TextStyle(
          color: p.ink,
          fontWeight: FontWeight.w700,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: p.border, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: p.border, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: p.accent, width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.ink,
          foregroundColor: p.paper,
          disabledBackgroundColor: p.screen,
          disabledForegroundColor: p.muted,
          elevation: 0,
          minimumSize: const Size(48, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          textStyle: const TextStyle(
            fontFamily: 'RocknRollOne',
            fontSize: 15,
            letterSpacing: 0.4,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.ink,
          side: BorderSide(color: p.border, width: 1.5),
          minimumSize: const Size(48, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          textStyle: const TextStyle(
            fontFamily: 'RocknRollOne',
            fontSize: 14,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.isDark ? p.accent : p.accentDark,
          minimumSize: const Size(44, 44),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.ink,
        contentTextStyle: TextStyle(color: p.paper, fontSize: 14),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: p.accent, width: 1.5),
        ),
      ),
    );
  }
}
