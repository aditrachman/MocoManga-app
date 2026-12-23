import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/manga.dart';
import 'auth_service.dart';
import 'firestore_rest.dart';

/// Ganti dengan email akun admin Tuan. Dipakai untuk membuka UI admin;
/// pembatasan tulis yang sebenarnya ada di Firestore rules.
const adminEmails = {'admin@gmail.com'};

bool isAdmin(String? email) => email != null && adminEmails.contains(email);

class CatalogService {
  static CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('manga');

  /// Katalog untuk halaman user, terbaru di atas.
  static Stream<List<MangaItem>> watch() => AuthService.useRest
      ? FirestoreRest.watchAll()
      : _col
            .orderBy('addedAt', descending: true)
            .snapshots()
            .map((s) => s.docs.map(MangaItem.fromDoc).toList());

  /// Satu manga live, dipakai halaman detail admin.
  static Stream<MangaItem?> watchOne(String id) => AuthService.useRest
      ? FirestoreRest.watchOne(id)
      : _col
            .doc(id)
            .snapshots()
            .map((d) => d.exists ? MangaItem.fromDoc(d) : null);

  static Future<String> addManga({
    required String title,
    required String author,
    required String genres,
    required String synopsis,
    required String coverUrl,
    int? sourceId,
  }) async {
    if (AuthService.useRest) {
      return FirestoreRest.addManga(
        title: title,
        author: author,
        genres: genres,
        synopsis: synopsis,
        coverUrl: coverUrl,
        sourceId: sourceId,
      );
    }
    final ref = await _col.add({
      'title': title,
      'author': author,
      'genres': genres,
      'synopsis': synopsis,
      'coverUrl': coverUrl,
      'sourceId': sourceId,
      'chapters': <Map<String, dynamic>>[],
      'addedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Tambah bab baru; nomor bab dihitung otomatis dari yang terakhir.
  static Future<int> addChapter(String mangaId, List<String> images) {
    if (AuthService.useRest) {
      return FirestoreRest.addChapter(mangaId, images);
    }
    final ref = _col.doc(mangaId);
    return FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final chapters = (snap.data()?['chapters'] as List?) ?? const [];
      var max = 0;
      for (final c in chapters) {
        final n = ((c as Map)['number'] as num?)?.toInt() ?? 0;
        if (n > max) max = n;
      }
      final next = max + 1;
      tx.update(ref, {
        'chapters': [
          ...chapters,
          {'number': next, 'images': images},
        ],
      });
      return next;
    });
  }

  /// Ganti daftar gambar satu bab. Nomor bab tetap, halaman ditimpa.
  static Future<void> updateChapter(
    String mangaId,
    int number,
    List<String> images,
  ) async {
    if (AuthService.useRest) {
      return FirestoreRest.updateChapter(mangaId, number, images);
    }
    final ref = _col.doc(mangaId);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final chapters = (snap.data()?['chapters'] as List?) ?? const [];
      tx.update(ref, {
        'chapters': chapters.map((c) {
          final m = Map<String, dynamic>.from(c as Map);
          if ((m['number'] as num?)?.toInt() != number) return m;
          return {...m, 'images': images};
        }).toList(),
      });
    });
  }
}
