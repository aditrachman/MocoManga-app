import 'package:cloud_firestore/cloud_firestore.dart';

class Chapter {
  const Chapter({required this.number, required this.images});

  final int number;
  final List<String> images;

  factory Chapter.fromMap(Map<String, dynamic> map) => Chapter(
        number: (map['number'] as num?)?.toInt() ?? 0,
        images: List<String>.from((map['images'] as List?) ?? const []),
      );

  Map<String, dynamic> toMap() => {'number': number, 'images': images};
}

/// Dokumen manga di Firestore: info dari AniList + daftar bab.
class MangaItem {
  const MangaItem({
    required this.id,
    required this.title,
    required this.author,
    required this.genres,
    required this.synopsis,
    required this.coverUrl,
    required this.chapters,
  });

  final String id;
  final String title;
  final String author;
  final String genres;
  final String synopsis;
  final String coverUrl;
  final List<Chapter> chapters;

  factory MangaItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      MangaItem.fromMap(doc.id, doc.data() ?? const <String, dynamic>{});

  factory MangaItem.fromMap(String id, Map<String, dynamic> d) {
    final chapters = ((d['chapters'] as List?) ?? const [])
        .map((e) => Chapter.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList()
      ..sort((a, b) => a.number.compareTo(b.number));
    return MangaItem(
      id: id,
      title: d['title'] as String? ?? 'Tanpa judul',
      author: d['author'] as String? ?? 'Anonim',
      genres: d['genres'] as String? ?? '',
      synopsis: d['synopsis'] as String? ?? '',
      coverUrl: d['coverUrl'] as String? ?? '',
      chapters: chapters,
    );
  }
}
