import 'dart:convert';

import 'package:home_library/home_library.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const _body = '''
{"docs": [
  {"title": "Кобзар", "author_name": ["Тарас Шевченко"],
   "first_publish_year": 1840, "number_of_pages_median": 320,
   "subject": ["Поезія", "Ukrainian"]},
  {"title": "Без сторінок", "author_name": ["Хтось"],
   "first_publish_year": 2000}
]}''';

http.Response _ok(String body) => http.Response.bytes(
  utf8.encode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  group('parseSearchResponse', () {
    test('перетворює записи на книги й рахує неповні', () {
      final result = parseSearchResponse(_body);
      expect(result.books, hasLength(1));
      expect(result.skipped, 1);
      expect(result.books.single.genre, 'поезія');
      expect(result.books.single.author, 'Тарас Шевченко');
    });

    test('рядок без JSON дає FormatException', () {
      expect(() => parseSearchResponse('<html>'), throwsFormatException);
    });

    test('JSON без масиву docs дає FormatException', () {
      expect(() => parseSearchResponse('{"a": 1}'), throwsFormatException);
    });
  });

  group('BookApiClient', () {
    test('надсилає запит на /search.json із параметрами', () async {
      final seen = <http.Request>[];
      final client = BookApiClient(
        MockClient((request) async {
          seen.add(request);
          return _ok(_body);
        }),
      );

      final result = await client.search('кобзар', limit: 3);

      final url = seen.single.url;
      expect(url.path, '/search.json');
      expect(url.queryParameters['q'], 'кобзар');
      expect(url.queryParameters['limit'], '3');
      expect(result.books, hasLength(1));
    });

    test('код відповіді не 2xx дає ApiException', () async {
      final client = BookApiClient(
        MockClient((request) async => http.Response('', 503)),
      );
      await expectLater(
        client.search('x'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            503,
          ),
        ),
      );
    });

    test('некоректне тіло дає FormatException', () async {
      final client = BookApiClient(
        MockClient((request) async => _ok('не JSON')),
      );
      await expectLater(client.search('x'), throwsFormatException);
    });
  });
}
