/// Клієнт зовнішнього REST API (Open Library) для пошуку книг.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../book.dart';

/// Поля, які просимо повернути в Open Library.
const searchFields =
    'title,author_name,first_publish_year,number_of_pages_median,subject';

/// Жанр для книг, у яких сервіс не повернув тем.
const unknownGenre = 'без жанру';

/// Виняток: сервер відповів кодом, відмінним від 2xx.
class ApiException implements Exception {
  /// Створює виняток для відповіді з кодом [statusCode] на запит [uri].
  const ApiException(this.statusCode, this.uri);

  /// Код відповіді.
  final int statusCode;

  /// Адреса запиту.
  final Uri uri;

  @override
  String toString() => 'ApiException: $uri → код $statusCode';
}

/// Результат пошуку: знайдені книги та кількість пропущених неповних записів.
typedef SearchResult = ({List<Book> books, int skipped});

/// Шукає книги в Open Library через переданий [http.Client].
///
/// Клієнт створює й закриває викликач: так один [http.Client] можна
/// використати для кількох запитів, а в тестах підмінити.
class BookApiClient {
  /// Створює клієнт; [baseUri] за замовчуванням — `https://openlibrary.org`.
  BookApiClient(this._client, {Uri? baseUri})
    : baseUri = baseUri ?? Uri.https('openlibrary.org');

  final http.Client _client;

  /// Адреса сервісу.
  final Uri baseUri;

  /// Шукає за запитом [query] і повертає не більше [limit] книг.
  ///
  /// Може кинути: [http.ClientException] або `SocketException`, якщо
  /// з'єднання немає; [ApiException], якщо код відповіді не 2xx;
  /// [FormatException], якщо тіло відповіді некоректне.
  Future<SearchResult> search(String query, {int limit = 10}) async {
    final uri = baseUri.replace(
      path: '/search.json',
      queryParameters: {'q': query, 'limit': '$limit', 'fields': searchFields},
    );
    final response = await _client.get(
      uri,
      headers: {'user-agent': 'home_library/4.0 (навчальний проєкт)'},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, uri);
    }
    return parseSearchResponse(utf8.decode(response.bodyBytes));
  }
}

/// Перетворює тіло відповіді Open Library [body] на книги.
///
/// Записи без назви, автора, року чи кількості сторінок пропускаються
/// й лише рахуються. Кидає [FormatException] для некоректного JSON.
SearchResult parseSearchResponse(String body) {
  final Object? decoded = jsonDecode(body);
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('відповідь не є JSON-об’єктом');
  }
  final docs = decoded['docs'];
  if (docs is! List<Object?>) {
    throw const FormatException('у відповіді немає масиву docs');
  }
  final books = <Book>[];
  var skipped = 0;
  for (final doc in docs) {
    final book = doc is Map<String, Object?> ? _bookFromDoc(doc) : null;
    if (book == null) {
      skipped++;
    } else {
      books.add(book);
    }
  }
  return (books: books, skipped: skipped);
}

Book? _bookFromDoc(Map<String, Object?> doc) {
  final title = doc['title'];
  final authors = doc['author_name'];
  final year = doc['first_publish_year'];
  final pages = doc['number_of_pages_median'];
  final subjects = doc['subject'];
  if (title is! String ||
      authors is! List<Object?> ||
      authors.isEmpty ||
      year is! int ||
      pages is! int) {
    return null;
  }
  final author = authors.first;
  if (author is! String) {
    return null;
  }
  final subject = subjects is List<Object?> && subjects.isNotEmpty
      ? subjects.first
      : null;
  return Book(
    author: author,
    title: title,
    year: year,
    pages: pages,
    genre: subject is String ? subject.toLowerCase() : unknownGenre,
  );
}
