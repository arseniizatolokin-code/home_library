/// Допоміжні функції та проміжні обробники HTTP-сервісу.
library;

import 'dart:convert';

import 'package:shelf/shelf.dart';

/// Заголовки відповідей з JSON у кодуванні UTF-8.
const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

/// Створює JSON-відповідь з кодом [status] і тілом [body].
///
/// Заголовок `content-type` завжди містить `charset=utf-8`, тому
/// українські літери передаються коректно. [headers] доповнюють заголовки.
Response jsonResponse(
  Object? body, {
  int status = 200,
  Map<String, String> headers = const {},
}) => Response(
  status,
  body: jsonEncode(body),
  headers: {...jsonHeaders, ...headers},
);

/// Створює JSON-відповідь з описом помилки [message] і кодом [status].
Response errorResponse(int status, String message, {Object? details}) =>
    jsonResponse({'error': message, 'details': ?details}, status: status);

/// Проміжний обробник журналювання: пише рядок на кожен запит у [sink].
///
/// Рядок містить метод, шлях із параметрами, код відповіді й тривалість.
Middleware requestLogger(StringSink sink) =>
    (Handler inner) => (Request request) async {
      final watch = Stopwatch()..start();
      final response = await inner(request);
      sink.writeln(
        '${request.method} /${request.url} -> ${response.statusCode} '
        '(${watch.elapsedMilliseconds} мс)',
      );
      return response;
    };

/// Проміжний обробник, що перетворює неочікуваний виняток на відповідь 500.
Middleware errorGuard() =>
    (Handler inner) => (Request request) async {
      try {
        return await inner(request);
      } on Exception catch (error) {
        return errorResponse(
          500,
          'внутрішня помилка сервера',
          details: '$error',
        );
      }
    };
