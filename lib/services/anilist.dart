import 'dart:convert';

import 'package:http/http.dart' as http;

/// Hasil pencarian dari AniList GraphQL (gratis, tanpa API key, CORS terbuka).
class SearchManga {
  const SearchManga({
    required this.sourceId,
    required this.title,
    required this.author,
    required this.genres,
    required this.synopsis,
    required this.coverUrl,
    this.chapters,
  });

  final int sourceId;
  final String title;
  final String author;
  final String genres;
  final String synopsis;
  final String coverUrl;
  final int? chapters;
}

const _query = r'''
query ($s: String) {
  Page(perPage: 12) {
    media(search: $s, type: MANGA, isAdult: false) {
      id
      title { romaji english }
      description
      coverImage { large }
      genres
      chapters
      staff(perPage: 2) { edges { role node { name { full } } } }
    }
  }
}
''';

List<SearchManga> parseAniListSearch(String body) {
  final root = jsonDecode(body) as Map<String, dynamic>;
  final page = root['data']?['Page'] as Map?;
  final media = (page?['media'] as List?) ?? const [];
  return media
      .map((raw) {
        final m = Map<String, dynamic>.from(raw as Map);
        final title = m['title'] as Map?;
        final english = title?['english'] as String?;
        final romaji = title?['romaji'] as String? ?? '';
        final staff = (m['staff']?['edges'] as List?) ?? const [];
        var author = '';
        for (final e in staff) {
          final edge = e as Map;
          final role = (edge['role'] as String?) ?? '';
          if (role.contains('Story') || role.contains('Art')) {
            author = (edge['node']?['name']?['full'] as String?) ?? '';
            break;
          }
        }
        return SearchManga(
          sourceId: (m['id'] as num?)?.toInt() ?? 0,
          title: (english != null && english.isNotEmpty) ? english : romaji,
          author: author,
          genres: ((m['genres'] as List?) ?? const []).join(', '),
          synopsis: stripHtml((m['description'] as String?) ?? ''),
          coverUrl: (m['coverImage']?['large'] as String?) ?? '',
          chapters: (m['chapters'] as num?)?.toInt(),
        );
      })
      .where((m) => m.title.isNotEmpty)
      .toList();
}

/// Buang tag HTML dari deskripsi AniList, rapikan spasi.
String stripHtml(String text) => text
    .replaceAll(RegExp(r'<[^>]+>'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

Future<List<SearchManga>> searchMangaAniList(String query) async {
  final res = await http
      .post(
        Uri.parse('https://graphql.anilist.co'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'query': _query,
          'variables': {'s': query},
        }),
      )
      .timeout(const Duration(seconds: 20));
  if (res.statusCode != 200) {
    throw Exception('AniList membalas ${res.statusCode}');
  }
  return parseAniListSearch(res.body);
}
