import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_options.dart';

/// Error autentikasi dari Firebase Auth REST API (dipakai di target Linux).
class AuthRestException implements Exception {
  const AuthRestException(this.code);

  final String code;

  @override
  String toString() => 'AuthRestException($code)';
}

/// Abstraksi Firebase Core + Auth lintas platform.
/// Android/Web/iOS/macOS/Windows memakai plugin resmi FlutterFire;
/// Linux desktop memakai Firebase Auth REST API karena FlutterFire belum
/// menyediakan plugin Linux.
class AuthService {
  static const _prefsKey = 'mocomanga_rest_auth_v1';
  static final _emailController = StreamController<String?>.broadcast();

  static _RestSession? _session;

  static bool get useRest =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;

  static String? get currentEmail =>
      useRest ? _session?.email : FirebaseAuth.instance.currentUser?.email;

  static Future<void> init() async {
    if (!useRest) {
      await Firebase.initializeApp(
        // web butuh options eksplisit; Android baca google-services.json.
        options: kIsWeb ? DefaultFirebaseOptions.web : null,
      );
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _session = _RestSession.fromJson(decoded);
      if (_session != null && _session!.isExpiringSoon) {
        await _refreshToken(clearOnReject: true);
      }
    } catch (_) {
      _session = null;
      await prefs.remove(_prefsKey);
    }
  }

  static Stream<String?> watchEmail() {
    if (!useRest) {
      return FirebaseAuth.instance
          .authStateChanges()
          .map((user) => user?.email);
    }
    return _watchRestEmail();
  }

  static Stream<String?> _watchRestEmail() async* {
    yield _session?.email;
    yield* _emailController.stream;
  }

  static Future<void> signIn(String email, String password) async {
    if (!useRest) {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return;
    }
    await _authenticate('accounts:signInWithPassword', email, password);
  }

  static Future<void> register(String email, String password) async {
    if (!useRest) {
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      return;
    }
    await _authenticate('accounts:signUp', email, password);
  }

  static Future<void> signOut() async {
    if (!useRest) {
      await FirebaseAuth.instance.signOut();
      return;
    }
    await _setSession(null);
  }

  static Future<String?> getIdToken({bool forceRefresh = false}) async {
    if (!useRest) {
      return FirebaseAuth.instance.currentUser?.getIdToken(forceRefresh);
    }
    final current = _session;
    if (current == null) return null;
    if (forceRefresh || current.isExpiringSoon) {
      await _refreshToken(clearOnReject: true);
    }
    return _session?.idToken;
  }

  static Future<void> _authenticate(
    String endpoint,
    String email,
    String password,
  ) async {
    final uri = Uri.parse(
      'https://identitytoolkit.googleapis.com/v1/$endpoint'
      '?key=${DefaultFirebaseOptions.web.apiKey}',
    );
    final res = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email,
            'password': password,
            'returnSecureToken': true,
          }),
        )
        .timeout(const Duration(seconds: 20));

    final body = _decodeJsonMap(res.body);
    if (res.statusCode != 200) {
      final rawMsg = (body['error']?['message'] as String?) ?? 'UNKNOWN';
      throw AuthRestException(normalizeRestErrorCode(rawMsg));
    }

    final expiresIn =
        int.tryParse((body['expiresIn'] ?? '3600').toString()) ?? 3600;
    final session = _RestSession(
      email: (body['email'] as String?) ?? email,
      idToken: body['idToken'] as String,
      refreshToken: body['refreshToken'] as String,
      expiresAtMs:
          DateTime.now().millisecondsSinceEpoch + expiresIn * 1000,
    );
    await _setSession(session);
  }

  static Future<void> _refreshToken({required bool clearOnReject}) async {
    final current = _session;
    if (current == null) return;
    final uri = Uri.parse(
      'https://securetoken.googleapis.com/v1/token'
      '?key=${DefaultFirebaseOptions.web.apiKey}',
    );
    final res = await http
        .post(
          uri,
          body: {
            'grant_type': 'refresh_token',
            'refresh_token': current.refreshToken,
          },
        )
        .timeout(const Duration(seconds: 20));

    if (res.statusCode == 200) {
      final body = _decodeJsonMap(res.body);
      final expiresIn =
          int.tryParse((body['expires_in'] ?? '3600').toString()) ?? 3600;
      await _setSession(
        _RestSession(
          email: current.email,
          idToken: body['id_token'] as String,
          refreshToken:
              (body['refresh_token'] as String?) ?? current.refreshToken,
          expiresAtMs:
              DateTime.now().millisecondsSinceEpoch + expiresIn * 1000,
        ),
      );
      return;
    }

    if (clearOnReject && res.statusCode >= 400 && res.statusCode < 500) {
      await _setSession(null);
    }
  }

  static Future<void> _setSession(_RestSession? session) async {
    _session = session;
    final prefs = await SharedPreferences.getInstance();
    if (session == null) {
      await prefs.remove(_prefsKey);
    } else {
      await prefs.setString(_prefsKey, jsonEncode(session.toJson()));
    }
    _emailController.add(session?.email);
  }

  static Map<String, dynamic> _decodeJsonMap(String body) {
    try {
      final parsed = jsonDecode(body);
      return parsed is Map<String, dynamic> ? parsed : const {};
    } catch (_) {
      return const {};
    }
  }

  /// Petakan pesan error Firebase Identity Toolkit REST ke kode SDK FlutterFire.
  static String normalizeRestErrorCode(String raw) {
    final code = raw.split(' ').first.trim();
    switch (code) {
      case 'INVALID_EMAIL':
        return 'invalid-email';
      case 'EMAIL_NOT_FOUND':
        return 'user-not-found';
      case 'INVALID_PASSWORD':
        return 'wrong-password';
      case 'INVALID_LOGIN_CREDENTIALS':
        return 'invalid-credential';
      case 'EMAIL_EXISTS':
        return 'email-already-in-use';
      case 'WEAK_PASSWORD':
        return 'weak-password';
      case 'TOO_MANY_ATTEMPTS_TRY_LATER':
        return 'too-many-requests';
      case 'USER_DISABLED':
        return 'user-disabled';
      default:
        return code.toLowerCase();
    }
  }

  static String friendlyErrorMessage(
    String code, {
    required bool registering,
  }) {
    switch (code) {
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau kata sandi salah.';
      case 'email-already-in-use':
        return 'Email ini sudah terdaftar. Silakan masuk.';
      case 'weak-password':
        return 'Kata sandi minimal 6 karakter.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Tunggu sebentar.';
      case 'user-disabled':
        return 'Akun ini sedang dinonaktifkan.';
      default:
        return 'Gagal ${registering ? 'mendaftar' : 'masuk'}. Coba lagi.';
    }
  }
}

class _RestSession {
  const _RestSession({
    required this.email,
    required this.idToken,
    required this.refreshToken,
    required this.expiresAtMs,
  });

  final String email;
  final String idToken;
  final String refreshToken;
  final int expiresAtMs;

  bool get isExpiringSoon =>
      DateTime.now().millisecondsSinceEpoch >= expiresAtMs - 60000;

  Map<String, dynamic> toJson() => {
    'email': email,
    'idToken': idToken,
    'refreshToken': refreshToken,
    'expiresAtMs': expiresAtMs,
  };

  static _RestSession? fromJson(Map<String, dynamic> json) {
    final email = json['email'];
    final idToken = json['idToken'];
    final refreshToken = json['refreshToken'];
    final expiresAtMs = json['expiresAtMs'];
    if (email is! String ||
        idToken is! String ||
        refreshToken is! String ||
        expiresAtMs is! int) {
      return null;
    }
    return _RestSession(
      email: email,
      idToken: idToken,
      refreshToken: refreshToken,
      expiresAtMs: expiresAtMs,
    );
  }
}
