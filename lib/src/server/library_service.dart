/// HTTP-сервіс домашньої бібліотеки на основі shelf.
library;

import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../async_repository.dart';
import '../book.dart';
import '../book_validator.dart';
import 'http_helpers.dart';

/// Повертає короткий стабільний ключ книги для адреси `/items/<id>`.
///
/// Це хеш FNV-1a від [Book.id] у шістнадцятковому записі: ключ не містить
/// пробілів і кирилиці, тож його зручно підставляти в адресу.
String bookKey(Book book) {
  var hash = 0x811c9dc5;
  for (final unit in utf8.encode(book.id)) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

/// Подання книги у відповідях API: ключ `id` і всі поля книги.
Map<String, Object?> bookToApi(Book book) => {
  'id': bookKey(book),
  ...book.toJson(),
};

/// Обробники маршрутів сервісу.
///
/// Сервіс не залежить від мережі: його [handler] можна викликати
/// напряму з об'єктом [Request], що й роблять тести.
class LibraryService {
  /// Створює сервіс над сховищем [_repository].
  ///
  /// [onChanged] викликається після додавання книги (наприклад, щоб
  /// зберегти файл). [log] отримує рядки журналу запитів. [clock]
  /// повертає поточну дату для перевірки значень.
  LibraryService(
    this._repository, {
    this._onChanged,
    this._log,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AsyncRepository<Book> _repository;
  final Future<void> Function(List<Book> books)? _onChanged;
  final StringSink? _log;
  final DateTime Function() _clock;

  /// Маршрутизатор сервісу.
  Router get router =>
      Router(
          notFoundHandler: (Request request) =>
              errorResponse(404, 'маршрут не знайдено'),
        )
        ..get('/items', list)
        ..get('/items/<id>', getOne)
        ..post('/items', create);

  /// Обробник із проміжними обробниками журналювання й захисту від помилок.
  Handler get handler {
    final log = _log;
    return const Pipeline()
        .addMiddleware(log == null ? (inner) => inner : requestLogger(log))
        .addMiddleware(errorGuard())
        .addHandler(router.call);
  }

  /// `GET /items`: перелік книг.
  ///
  /// Параметри запиту: `genre`, `author` (частина імені), `minPages`,
  /// `maxPages`, `read` (`true` або `false`), `sort` (`title`, `year`,
  /// `pages`). Некоректний параметр дає відповідь 400.
  Future<Response> list(Request request) async {
    try {
      final query = request.url.queryParameters;
      final genre = query['genre'];
      final author = query['author']?.toLowerCase();
      final minPages = _intParam(query, 'minPages');
      final maxPages = _intParam(query, 'maxPages');
      final read = _boolParam(query, 'read');
      final books = [
        for (final book in await _repository.loadAll())
          if ((genre == null || book.genre == genre) &&
              (author == null || book.author.toLowerCase().contains(author)) &&
              (minPages == null || book.pages >= minPages) &&
              (maxPages == null || book.pages <= maxPages) &&
              (read == null || book.isRead == read))
            book,
      ];
      switch (query['sort']) {
        case null:
          break;
        case 'title':
          books.sort((a, b) => a.title.compareTo(b.title));
        case 'year':
          books.sort((a, b) => a.year.compareTo(b.year));
        case 'pages':
          books.sort((a, b) => a.pages.compareTo(b.pages));
        case final other:
          throw FormatException('невідоме значення sort: "$other"');
      }
      return jsonResponse([for (final book in books) bookToApi(book)]);
    } on FormatException catch (error) {
      return errorResponse(400, error.message);
    }
  }

  /// `GET /items/<id>`: одна книга або 404, якщо її немає.
  Future<Response> getOne(Request request, String id) async {
    final books = await _repository.loadAll();
    final book = books.where((b) => bookKey(b) == id).firstOrNull;
    if (book == null) {
      return errorResponse(404, 'книгу "$id" не знайдено');
    }
    return jsonResponse(bookToApi(book));
  }

  /// `POST /items`: створює книгу з тіла запиту.
  ///
  /// Відповіді: 201 (створено), 400 (некоректне тіло чи значення),
  /// 409 (така книга вже є).
  Future<Response> create(Request request) async {
    try {
      final Object? decoded = jsonDecode(await request.readAsString());
      if (decoded is! Map<String, Object?>) {
        throw const FormatException('тіло запиту має бути JSON-об’єктом');
      }
      final book = Book.fromJson(decoded);
      final problems = validateBook(book, today: _clock());
      if (problems.isNotEmpty) {
        return errorResponse(400, 'некоректні значення', details: problems);
      }
      if (await _repository.load(book.id) != null) {
        return errorResponse(409, 'така книга вже є');
      }
      await _repository.save(book);
      await _onChanged?.call(await _repository.loadAll());
      return jsonResponse(
        bookToApi(book),
        status: 201,
        headers: {'location': '/items/${bookKey(book)}'},
      );
    } on FormatException catch (error) {
      return errorResponse(400, error.message);
    }
  }
}

int? _intParam(Map<String, String> query, String name) {
  final text = query[name];
  if (text == null) {
    return null;
  }
  final value = int.tryParse(text);
  if (value == null) {
    throw FormatException('параметр $name має бути цілим числом: "$text"');
  }
  return value;
}

bool? _boolParam(Map<String, String> query, String name) {
  final text = query[name];
  return switch (text) {
    null => null,
    'true' => true,
    'false' => false,
    _ => throw FormatException('параметр $name має бути true або false'),
  };
}
