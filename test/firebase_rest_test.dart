import 'package:flutter_test/flutter_test.dart';

import 'package:mocomanga/models/manga.dart';
import 'package:mocomanga/services/auth_service.dart';
import 'package:mocomanga/services/firestore_rest.dart';

void main() {
  test('FirestoreRest decodeDocument & MangaItem.fromMap', () {
    final doc = <String, dynamic>{
      'name':
          'projects/mocomanga-f6502/databases/(default)/documents/manga/abc123',
      'updateTime': '2026-12-23T02:00:00.000Z',
      'fields': {
        'title': {'stringValue': 'One Piece'},
        'author': {'stringValue': 'Eiichirou Oda'},
        'genres': {'stringValue': 'Action, Adventure'},
        'synopsis': {'stringValue': 'Bajak laut.'},
        'coverUrl': {'stringValue': 'https://example.com/cover.jpg'},
        'sourceId': {'integerValue': '30013'},
        'chapters': {
          'arrayValue': {
            'values': [
              {
                'mapValue': {
                  'fields': {
                    'number': {'integerValue': '2'},
                    'images': {
                      'arrayValue': {
                        'values': [
                          {'stringValue': 'https://example.com/2-1.jpg'},
                        ],
                      },
                    },
                  },
                },
              },
              {
                'mapValue': {
                  'fields': {
                    'number': {'integerValue': '1'},
                    'images': {
                      'arrayValue': {
                        'values': [
                          {'stringValue': 'https://example.com/1-1.jpg'},
                          {'stringValue': 'https://example.com/1-2.jpg'},
                        ],
                      },
                    },
                  },
                },
              },
            ],
          },
        },
      },
    };

    final parsed = FirestoreRest.decodeDocument(doc);
    expect(parsed.id, 'abc123');
    expect(parsed.updateTime, '2026-12-23T02:00:00.000Z');

    final manga = MangaItem.fromMap(parsed.id, parsed.fields);
    expect(manga.id, 'abc123');
    expect(manga.title, 'One Piece');
    expect(manga.chapters, hasLength(2));
    // Terurut menaik berdasarkan nomor bab.
    expect(manga.chapters[0].number, 1);
    expect(manga.chapters[0].images, [
      'https://example.com/1-1.jpg',
      'https://example.com/1-2.jpg',
    ]);
    expect(manga.chapters[1].number, 2);
  });

  test('FirestoreRest encodeFields -> decodeFields round-trip', () {
    final encoded = FirestoreRest.encodeFields({
      'title': 'Berserk',
      'sourceId': null,
      'chapters': [
        {
          'number': 1,
          'images': ['https://example.com/p1.jpg'],
        },
      ],
    });
    final decoded = FirestoreRest.decodeFields(encoded);
    expect(decoded['title'], 'Berserk');
    expect(decoded['sourceId'], isNull);
    expect(decoded['chapters'], [
      {
        'number': 1,
        'images': ['https://example.com/p1.jpg'],
      },
    ]);
  });

  test('AuthService memetakan error REST API ke pesan ramah', () {
    expect(
      AuthService.normalizeRestErrorCode('INVALID_LOGIN_CREDENTIALS'),
      'invalid-credential',
    );
    expect(
      AuthService.normalizeRestErrorCode(
        'WEAK_PASSWORD : Password should be at least 6 characters',
      ),
      'weak-password',
    );
    expect(
      AuthService.normalizeRestErrorCode(
        'TOO_MANY_ATTEMPTS_TRY_LATER : Access to this account has been temporarily disabled',
      ),
      'too-many-requests',
    );
    expect(
      AuthService.friendlyErrorMessage('invalid-credential', registering: false),
      'Email atau kata sandi salah.',
    );
    expect(
      AuthService.friendlyErrorMessage('weak-password', registering: true),
      'Kata sandi minimal 6 karakter.',
    );
  });
}
