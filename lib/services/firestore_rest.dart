import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../firebase_options.dart';
import '../models/manga.dart';
import 'auth_service.dart';

class FirestoreRestException implements Exception {
  const FirestoreRestException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Akses Cloud Firestore lewat REST API untuk target Linux desktop.
class FirestoreRest {
  static final _projectId = DefaultFirebaseOptions.web.projectId;
  static final _baseUrl =
      'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents';
  static final _changes = StreamController<void>.broadcast();
  static final _rng = Random.secure();

  static Stream<List<MangaItem>> watchAll() => _pollStream(fetchAll);

  static Stream<MangaItem?> watchOne(String id) =>
      _pollStream(() => fetchOne(id));

  static Stream<T> _pollStream<T>(Future<T> Function() loader) {
    late StreamController<T> controller;
    Timer? timer;
    StreamSubscription<void>? changeSub;
    var fetching = false;

    Future<void> pull() async {
      if (fetching || controller.isClosed) return;
      fetching = true;
      try {
        final data = await loader();
        if (!controller.isClosed) controller.add(data);
      } catch (e, st) {
        if (!controller.isClosed) controller.addError(e, st);
      } finally {
        fetching = false;
      }
    }

    controller = StreamController<T>(
      onListen: () {
        pull();
        timer = Timer.periodic(const Duration(seconds: 10), (_) => pull());
        changeSub = _changes.stream.listen((_) => pull());
      },
      onCancel: () {
        timer?.cancel();
        changeSub?.cancel();
      },
    );
    return controller.stream;
  }

  static Future<List<MangaItem>> fetchAll() async {
    final res = await _authorizedRequest(
      (token) => http.post(
        Uri.parse('$_baseUrl:runQuery'),
        headers: _headers(token),
        body: jsonEncode({
          'structuredQuery': {
            'from': [
              {'collectionId': 'manga'},
            ],
            'orderBy': [
              {
                'field': {'fieldPath': 'addedAt'},
                'direction': 'DESCENDING',
              },
            ],
          },
        }),
      ),
    );
    if (res.statusCode != 200) {
      throw FirestoreRestException(_extractError(res));
    }
    final rows = jsonDecode(res.body) as List<dynamic>;
    final items = <MangaItem>[];
    for (final row in rows) {
      final doc = (row as Map<String, dynamic>)['document'];
      if (doc is Map<String, dynamic>) {
        final parsed = decodeDocument(doc);
        items.add(MangaItem.fromMap(parsed.id, parsed.fields));
      }
    }
    return items;
  }

  static Future<MangaItem?> fetchOne(String id) async {
    final doc = await _getRawDocument(id);
    if (doc == null) return null;
    return MangaItem.fromMap(doc.id, doc.fields);
  }

  static Future<String> addManga({
    required String title,
    required String author,
    required String genres,
    required String synopsis,
    required String coverUrl,
    int? sourceId,
  }) async {
    final id = _randomDocId();
    final docName =
        'projects/$_projectId/databases/(default)/documents/manga/$id';
    final res = await _authorizedRequest(
      (token) => http.post(
        Uri.parse('$_baseUrl:commit'),
        headers: _headers(token),
        body: jsonEncode({
          'writes': [
            {
              'currentDocument': {'exists': false},
              'update': {
                'name': docName,
                'fields': encodeFields({
                  'title': title,
                  'author': author,
                  'genres': genres,
                  'synopsis': synopsis,
                  'coverUrl': coverUrl,
                  'sourceId': sourceId,
                  'chapters': <Map<String, dynamic>>[],
                }),
              },
              'updateTransforms': [
                {'fieldPath': 'addedAt', 'setToServerValue': 'REQUEST_TIME'},
              ],
            },
          ],
        }),
      ),
    );
    if (res.statusCode != 200) {
      throw FirestoreRestException(_extractError(res));
    }
    _changes.add(null);
    return id;
  }

  static Future<int> addChapter(String mangaId, List<String> images) async {
    var addedNumber = 0;
    await _mutateChapters(mangaId, (chapters) {
      var max = 0;
      for (final c in chapters) {
        final n = (c['number'] as num?)?.toInt() ?? 0;
        if (n > max) max = n;
      }
      addedNumber = max + 1;
      return [
        ...chapters,
        {'number': addedNumber, 'images': images},
      ];
    });
    return addedNumber;
  }

  static Future<void> updateChapter(
    String mangaId,
    int number,
    List<String> images,
  ) async {
    await _mutateChapters(mangaId, (chapters) {
      return chapters.map((c) {
        if ((c['number'] as num?)?.toInt() != number) return c;
        return {...c, 'images': images};
      }).toList();
    });
  }

  static Future<void> _mutateChapters(
    String mangaId,
    List<Map<String, dynamic>> Function(List<Map<String, dynamic>> current)
        transform,
  ) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      final doc = await _getRawDocument(mangaId);
      if (doc == null) {
        throw const FirestoreRestException('Manga tidak ditemukan.');
      }
      final rawChapters = (doc.fields['chapters'] as List?) ?? const [];
      final current = rawChapters
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final next = transform(current);

      final uri = Uri.parse('$_baseUrl/manga/$mangaId').replace(
        queryParameters: {
          'updateMask.fieldPaths': 'chapters',
          if (doc.updateTime != null)
            'currentDocument.updateTime': doc.updateTime!,
        },
      );
      final res = await _authorizedRequest(
        (token) => http.patch(
          uri,
          headers: _headers(token),
          body: jsonEncode({
            'fields': encodeFields({'chapters': next}),
          }),
        ),
      );
      if (res.statusCode == 200) {
        _changes.add(null);
        return;
      }
      if ((res.statusCode == 409 || res.statusCode == 412) && attempt < 2) {
        continue;
      }
      throw FirestoreRestException(_extractError(res));
    }
  }

  static Future<({String id, Map<String, dynamic> fields, String? updateTime})?>
      _getRawDocument(String id) async {
    final res = await _authorizedRequest(
      (token) => http.get(
        Uri.parse('$_baseUrl/manga/$id'),
        headers: _headers(token),
      ),
    );
    if (res.statusCode == 404) return null;
    if (res.statusCode != 200) {
      throw FirestoreRestException(_extractError(res));
    }
    return decodeDocument(jsonDecode(res.body) as Map<String, dynamic>);
  }

  static Future<http.Response> _authorizedRequest(
    Future<http.Response> Function(String? token) call,
  ) async {
    var token = await AuthService.getIdToken();
    var res = await call(token).timeout(const Duration(seconds: 20));
    if (res.statusCode == 401) {
      token = await AuthService.getIdToken(forceRefresh: true);
      if (token != null) {
        res = await call(token).timeout(const Duration(seconds: 20));
      }
    }
    return res;
  }

  static Map<String, String> _headers(String? token) => {
    'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  static String _extractError(http.Response res) {
    try {
      final parsed = jsonDecode(res.body);
      if (parsed is Map && parsed['error'] is Map) {
        final msg = parsed['error']['message'];
        if (msg is String && msg.isNotEmpty) return msg;
      }
    } catch (_) {}
    return 'Firestore error (${res.statusCode})';
  }

  static String _randomDocId() {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    return List.generate(
      20,
      (_) => chars[_rng.nextInt(chars.length)],
    ).join();
  }

  static ({String id, Map<String, dynamic> fields, String? updateTime})
      decodeDocument(Map<String, dynamic> doc) {
    final name = (doc['name'] as String?) ?? '';
    final id = name.split('/').last;
    final rawFields =
        (doc['fields'] as Map?)?.cast<String, dynamic>() ?? const {};
    return (
      id: id,
      fields: decodeFields(rawFields),
      updateTime: doc['updateTime'] as String?,
    );
  }

  static Map<String, dynamic> decodeFields(Map<String, dynamic> fields) {
    return fields.map(
      (k, v) => MapEntry(k, decodeValue(Map<String, dynamic>.from(v as Map))),
    );
  }

  static dynamic decodeValue(Map<String, dynamic> raw) {
    if (raw.containsKey('stringValue')) return raw['stringValue'];
    if (raw.containsKey('integerValue')) {
      return int.tryParse(raw['integerValue'].toString()) ?? 0;
    }
    if (raw.containsKey('doubleValue')) {
      return (raw['doubleValue'] as num).toDouble();
    }
    if (raw.containsKey('booleanValue')) return raw['booleanValue'] as bool;
    if (raw.containsKey('nullValue')) return null;
    if (raw.containsKey('timestampValue')) return raw['timestampValue'];
    if (raw.containsKey('arrayValue')) {
      final values =
          ((raw['arrayValue'] as Map?)?['values'] as List?) ?? const [];
      return values
          .map((v) => decodeValue(Map<String, dynamic>.from(v as Map)))
          .toList();
    }
    if (raw.containsKey('mapValue')) {
      final fields =
          ((raw['mapValue'] as Map?)?['fields'] as Map?)
              ?.cast<String, dynamic>() ??
          const {};
      return decodeFields(fields);
    }
    return null;
  }

  static Map<String, dynamic> encodeFields(Map<String, dynamic> map) {
    return map.map((k, v) => MapEntry(k, encodeValue(v)));
  }

  static Map<String, dynamic> encodeValue(dynamic value) {
    if (value == null) return const {'nullValue': null};
    if (value is String) return {'stringValue': value};
    if (value is bool) return {'booleanValue': value};
    if (value is int) return {'integerValue': value.toString()};
    if (value is double) return {'doubleValue': value};
    if (value is DateTime) {
      return {'timestampValue': value.toUtc().toIso8601String()};
    }
    if (value is List) {
      return {
        'arrayValue': {
          'values': value.map(encodeValue).toList(),
        },
      };
    }
    if (value is Map) {
      final fields = <String, dynamic>{};
      value.forEach((k, v) {
        fields[k.toString()] = encodeValue(v);
      });
      return {
        'mapValue': {'fields': fields},
      };
    }
    return {'stringValue': value.toString()};
  }
}
