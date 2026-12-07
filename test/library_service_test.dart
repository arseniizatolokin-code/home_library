import 'dart:convert';

import 'package:home_library/home_library.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Книга для тестів: прочитана.
final kobzar = Book(
  author: 'Тарас Шевченко',
  title: 'Кобзар',
  year: 1840,
  pages: 320,
  genre: 'поезія',
  readDate: DateTime(2025, 3, 14),
);

/// Книга для тестів: непрочитана.
const tigrolovy = Book(
  author: 'Іван Багряний',
  title: 'Тигролови',
  year: 1944,
  pages: 352,
  genre: 'пригоди',
);

final _newBook = jsonEncode({
  'author': 'Іван Багряний',
  'title': 'Сад Гетсиманський',
  'year': 1950,
  'pages': 400,
  'genre': 'роман',
  'readDate': null,
});

Uri _url(String path, [Map<String, String>? query]) =>
    Uri.http('localhost', path, query);

Future<List<Object?>> _items(Response response) async {
  final Object? decoded = jsonDecode(await response.readAsString());
  return decoded is List<Object?>
      ? decoded
      : throw StateError('очікувався масив');
}

void main() {
  group('LibraryService', () {
    final repository = AsyncRepository<Book>(delay: Duration.zero);
    final logs = StringBuffer();
    var saved = 0;
    final handler = LibraryService(
      repository,
      log: logs,
      clock: () => DateTime(2026, 12, 6),
      onChanged: (books) async => saved = books.length,
    ).handler;

    Future<Response> send(String method, Uri url, {String? body}) async =>
        handler(Request(method, url, body: body));

    setUp(() async {
      await repository.clear();
      await repository.save(kobzar);
      await repository.save(tigrolovy);
      logs.clear();
      saved = 0;
    });

    test('GET /items повертає всі книги в UTF-8', () async {
      final response = await send('GET', _url('/items'));

      expect(response.statusCode, 200);
      expect(response.headers['content-type'], contains('charset=utf-8'));
      expect(await _items(response), hasLength(2));
    });

    test('GET /items?genre= фільтрує за жанром', () async {
      final response = await send('GET', _url('/items', {'genre': 'поезія'}));
      final items = await _items(response);
      expect(items, hasLength(1));
      expect(jsonEncode(items), contains('Кобзар'));
    });

    test('GET /items?read=false і minPages поєднуються', () async {
      final response = await send(
        'GET',
        _url('/items', {'read': 'false', 'minPages': '300'}),
      );
      expect(jsonEncode(await _items(response)), contains('Тигролови'));
    });

    test('GET /items?sort=pages сортує за сторінками', () async {
      final response = await send('GET', _url('/items', {'sort': 'pages'}));
      final text = jsonEncode(await _items(response));
      expect(text.indexOf('Кобзар'), lessThan(text.indexOf('Тигролови')));
    });

    test('некоректний параметр дає 400', () async {
      final response = await send('GET', _url('/items', {'minPages': 'abc'}));
      expect(response.statusCode, 400);
      expect(await response.readAsString(), contains('minPages'));
    });

    test('GET /items/<id> повертає книгу за ключем', () async {
      final response = await send('GET', _url('/items/${bookKey(kobzar)}'));
      expect(response.statusCode, 200);
      expect(await response.readAsString(), contains('Кобзар'));
    });

    test('GET /items/<id> для відсутньої книги дає 404', () async {
      final response = await send('GET', _url('/items/00000000'));
      expect(response.statusCode, 404);
    });

    test('POST /items створює книгу й повертає 201 з Location', () async {
      final response = await send('POST', _url('/items'), body: _newBook);

      expect(response.statusCode, 201);
      expect(response.headers['location'], startsWith('/items/'));
      expect(await repository.loadAll(), hasLength(3));
      expect(saved, 3);
    });

    test('POST із поламаним JSON дає 400', () async {
      final response = await send('POST', _url('/items'), body: '{не json');
      expect(response.statusCode, 400);
    });

    test('POST із неправильним типом поля дає 400', () async {
      final body = jsonEncode({
        'author': 'А',
        'title': 'Н',
        'year': 'дві тисячі',
        'pages': 10,
        'genre': 'ж',
      });
      final response = await send('POST', _url('/items'), body: body);
      expect(response.statusCode, 400);
      expect(await response.readAsString(), contains('year'));
    });

    test('POST зі значенням поза діапазоном дає 400', () async {
      final body = jsonEncode({
        'author': 'А',
        'title': 'Н',
        'year': 2000,
        'pages': 0,
        'genre': 'ж',
        'readDate': null,
      });
      final response = await send('POST', _url('/items'), body: body);
      expect(response.statusCode, 400);
      expect(await response.readAsString(), contains('сторінок'));
    });

    test('POST дубліката дає 409', () async {
      final body = jsonEncode(tigrolovy.toJson());
      final response = await send('POST', _url('/items'), body: body);
      expect(response.statusCode, 409);
    });

    test('невідомий маршрут дає 404 у форматі JSON', () async {
      final response = await send('GET', _url('/nothing'));
      expect(response.statusCode, 404);
      expect(response.headers['content-type'], contains('application/json'));
    });

    test('проміжний обробник журналює запити', () async {
      await send('GET', _url('/items'));
      await send('GET', _url('/items/00000000'));
      expect(logs.toString(), contains('GET /items -> 200'));
      expect(logs.toString(), contains('GET /items/00000000 -> 404'));
    });
  });

  group('bookKey', () {
    test('ключ стабільний і складається з 8 шістнадцяткових цифр', () {
      expect(bookKey(tigrolovy), bookKey(tigrolovy));
      expect(bookKey(tigrolovy), matches(RegExp(r'^[0-9a-f]{8}$')));
    });

    test('різні книги мають різні ключі', () {
      expect(bookKey(kobzar), isNot(bookKey(tigrolovy)));
    });
  });
}
