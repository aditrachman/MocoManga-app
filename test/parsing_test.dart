import 'package:flutter_test/flutter_test.dart';

import 'package:mocomanga/services/anilist.dart';
import 'package:mocomanga/services/bulk_urls.dart';

void main() {
  test('bulk URL: urutan dijaga, baris sampah diabaikan', () {
    final urls = parseBulkImageUrls(
      ' https://img.komiku.org/2189962-2.jpg\n\n'
      'bukan url\n'
      'http://img.komiku.org/2189962-3.jpg  ',
    );
    expect(urls, [
      'https://img.komiku.org/2189962-2.jpg',
      'http://img.komiku.org/2189962-3.jpg',
    ]);
  });

  test('AniList search: field utama terisi, HTML dibersihkan', () {
    const body = '''
{"data":{"Page":{"media":[{
"id":30013,
"title":{"romaji":"ONE PIECE","english":"One Piece"},
"description":"<i>One Piece</i> is a story.<br>Luffy sails.  ",
"coverImage":{"large":"https://x/large.jpg"},
"genres":["Action","Adventure"],
"chapters":null,
"staff":{"edges":[
  {"role":"Assistant","node":{"name":{"full":"Orang Lain"}}},
  {"role":"Story & Art","node":{"name":{"full":"Eiichirou Oda"}}}
]}
}]}}}
''';
    final list = parseAniListSearch(body);
    expect(list, hasLength(1));
    final m = list.single;
    expect(m.sourceId, 30013);
    expect(m.title, 'One Piece');
    expect(m.author, 'Eiichirou Oda');
    expect(m.genres, 'Action, Adventure');
    expect(m.synopsis, 'One Piece is a story. Luffy sails.');
    expect(m.coverUrl, 'https://x/large.jpg');
  });

  test('AniList search: data kosong aman', () {
    expect(parseAniListSearch('{"data":{"Page":{"media":[]}}}'), isEmpty);
  });
}
