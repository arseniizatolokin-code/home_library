import 'dart:convert';
import 'dart:io';

import 'package:home_library/home_library.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

typedef _Run = ({int code, String out, String err});

const _searchBody =
    '{"docs": [{"title": "Кобзар", "author_name": ["Тарас Шевченко"], '
    '"first_publish_year": 1840, "number_of_pages_median": 320, '
    '"subject": ["Поезія"]}]}';

/// Клієнт, який запам'ятовує, чи його закрили.
class _SpyClient extends http.BaseClient {
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(Stream.value(utf8.encode(_searchBody)), 200);

  @override
  void close() {
    closed = true;
    super.close();
  }
}

Future<_Run> _run(
  List<String> arguments, {
  http.Client Function()? createClient,
}) async {
  final out = StringBuffer();
  final err = StringBuffer();
  final code = await runCli(
    arguments,
    out: out,
    err: err,
    createClient: createClient,
    clock: () => DateTime(2026, 12, 6),
  );
  return (code: code, out: out.toString(), err: err.toString());
}

void main() {
  final dir = Directory.systemTemp.createTempSync('home_library_cli_');
  var counter = 0;

  /// Шлях до нового порожнього файлу даних для кожного тесту.
  String freshFile() => p.join(dir.path, 'data${counter++}.json');

  tearDownAll(() => dir.deleteSync(recursive: true));

  group('розбір аргументів', () {
    test('без аргументів друкує довідку зі списком команд', () async {
      final result = await _run([]);
      expect(result.code, ExitCodes.ok);
      expect(result.out, allOf(contains('list'), contains('fetch')));
    });

    test('невідома команда дає код 64', () async {
      final result = await _run(['bogus']);
      expect(result.code, ExitCodes.usage);
      expect(result.err, isNotEmpty);
    });

    test('add без обов’язкових опцій дає код 64', () async {
      final result = await _run(['--file', freshFile(), 'add']);
      expect(result.code, ExitCodes.usage);
    });
  });

  group('add і list', () {
    test('додана книга з’являється у списку', () async {
      final file = freshFile();
      final added = await _run([
        '--file',
        file,
        'add',
        '--author',
        'Автор',
        '--title',
        'Назва',
        '--year',
        '2000',
        '--pages',
        '100',
        '--genre',
        'роман',
      ]);
      final listed = await _run(['--file', file, 'list']);

      expect(added.code, ExitCodes.ok);
      expect(listed.out, contains('Назва (2000)'));
      expect(listed.out, contains('Разом: 1'));
    });

    test('повторне додавання тієї самої книги дає код 65', () async {
      final file = freshFile();
      final args = [
        '--file',
        file,
        'add',
        '--author',
        'А',
        '--title',
        'Н',
        '--year',
        '2000',
        '--pages',
        '100',
      ];
      await _run(args);
      final again = await _run(args);
      expect(again.code, ExitCodes.data);
      expect(again.err, contains('вже є'));
    });

    test('значення поза діапазоном відхиляються', () async {
      final result = await _run([
        '--file',
        freshFile(),
        'add',
        '--author',
        'А',
        '--title',
        'Н',
        '--year',
        '3000',
        '--pages',
        '100',
      ]);
      expect(result.code, ExitCodes.data);
      expect(result.err, contains('поза діапазоном'));
    });

    test('list фільтрує за жанром і сортує за роком', () async {
      final file = freshFile();
      for (final (title, year, genre) in [
        ('Б', '2001', 'роман'),
        ('А', '1999', 'роман'),
        ('В', '2000', 'драма'),
      ]) {
        await _run([
          '--file',
          file,
          'add',
          '--author',
          'Автор',
          '--title',
          title,
          '--year',
          year,
          '--pages',
          '100',
          '--genre',
          genre,
        ]);
      }

      final result = await _run([
        '--file',
        file,
        'list',
        '--genre',
        'роман',
        '--sort',
        'year',
      ]);

      expect(result.out.indexOf('А (1999)'), lessThan(result.out.indexOf('Б')));
      expect(result.out, isNot(contains('В (2000)')));
    });
  });

  group('імпорт CSV', () {
    test('імпорт рахує рядки, книги й помилки', () async {
      final csv = p.join(dir.path, 'import.csv');
      File(csv).writeAsStringSync(
        'Автор;Книга 1;2000;100;роман;\n'
        'зламаний рядок\n'
        'Автор;Книга 2;2001;200;драма;\n',
      );
      final result = await _run([
        '--file',
        freshFile(),
        'import',
        '--csv',
        csv,
      ]);

      expect(result.code, ExitCodes.ok);
      expect(result.out, contains('Рядків: 3, книг: 2, помилок: 1'));
      expect(result.err, contains('Рядок 2'));
    });

    test('generate створює файл, який імпортується повністю', () async {
      final csv = p.join(dir.path, 'generated.csv');
      final generated = await _run([
        'generate',
        '--csv',
        csv,
        '--count',
        '500',
      ]);
      final imported = await _run([
        '--file',
        freshFile(),
        'import',
        '--csv',
        csv,
      ]);

      expect(generated.code, ExitCodes.ok);
      expect(imported.out, contains('книг: 500, помилок: 0'));
    });
  });

  group('fetch і три рівні відмов', () {
    test('успішна відповідь друкується й зберігається', () async {
      final file = freshFile();
      final result = await _run(
        ['--file', file, 'fetch', 'кобзар', '--save'],
        createClient: () => MockClient(
          (request) async => http.Response.bytes(
            utf8.encode(_searchBody),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      final listed = await _run(['--file', file, 'list']);

      expect(result.code, ExitCodes.ok);
      expect(result.out, contains('Кобзар (1840)'));
      expect(listed.out, contains('Разом: 1'));
    });

    test('немає з’єднання: ClientException дає код 69', () async {
      final result = await _run(
        ['--file', freshFile(), 'fetch', 'x'],
        createClient: () => MockClient(
          (request) async => throw http.ClientException('мережі немає'),
        ),
      );
      expect(result.code, ExitCodes.unavailable);
      expect(result.err, contains('Немає з’єднання'));
    });

    test('код відповіді не 2xx дає код 76', () async {
      final result = await _run(
        ['--file', freshFile(), 'fetch', 'x'],
        createClient: () =>
            MockClient((request) async => http.Response('', 500)),
      );
      expect(result.code, ExitCodes.protocol);
    });

    test('некоректне тіло відповіді дає код 65', () async {
      final result = await _run(
        ['--file', freshFile(), 'fetch', 'x'],
        createClient: () => MockClient(
          (request) async => http.Response.bytes(utf8.encode('не JSON'), 200),
        ),
      );
      expect(result.code, ExitCodes.data);
      expect(result.err, contains('Некоректна відповідь'));
    });

    test('клієнт закривається навіть після успіху', () async {
      final spy = _SpyClient();
      await _run([
        '--file',
        freshFile(),
        'fetch',
        'x',
      ], createClient: () => spy);
      expect(spy.closed, isTrue);
    });

    test('fetch без запиту дає код 64', () async {
      final result = await _run(['--file', freshFile(), 'fetch']);
      expect(result.code, ExitCodes.usage);
    });
  });
}
