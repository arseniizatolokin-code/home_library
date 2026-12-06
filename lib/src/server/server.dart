/// Запуск HTTP-сервісу з командного рядка.
library;

import 'dart:io';

import 'package:args/args.dart';
import 'package:shelf/shelf_io.dart' as io;

import '../async_repository.dart';
import '../book.dart';
import '../cli/exit_codes.dart';
import '../storage/json_storage.dart';
import 'library_service.dart';

/// Порт сервісу за замовчуванням.
const defaultPort = 8080;

/// Запускає сервіс за аргументами [arguments] і повертає код завершення.
///
/// Опції: `--port`/`-p` (порт) і `--file`/`-f` (файл JSON з даними).
/// Після успішного запуску функція повертає керування, а сервер лишається
/// працювати, доки процес не зупинять.
Future<int> runServer(
  List<String> arguments, {
  required StringSink out,
  required StringSink err,
}) async {
  final parser = ArgParser()
    ..addOption('port', abbr: 'p', defaultsTo: '$defaultPort')
    ..addOption('file', abbr: 'f', defaultsTo: defaultDataPath)
    ..addFlag('help', abbr: 'h', negatable: false);
  try {
    final results = parser.parse(arguments);
    if (results.flag('help')) {
      out.writeln('Використання: server [--port N] [--file шлях]');
      out.writeln(parser.usage);
      return ExitCodes.ok;
    }
    final port = int.tryParse(results.option('port') ?? '');
    if (port == null || port < 0 || port > 65535) {
      err.writeln('--port має бути числом від 0 до 65535');
      return ExitCodes.usage;
    }
    final storage = JsonStorage(results.option('file') ?? defaultDataPath);
    final repository = AsyncRepository<Book>(delay: Duration.zero);
    for (final book in await storage.load()) {
      await repository.save(book);
    }
    final service = LibraryService(
      repository,
      onChanged: storage.save,
      log: out,
    );
    final server = await io.serve(
      service.handler,
      InternetAddress.loopbackIPv4,
      port,
    );
    out.writeln('Сервіс запущено: http://localhost:${server.port}/items');
    return ExitCodes.ok;
  } on FormatException catch (error) {
    err.writeln('Некоректні аргументи: ${error.message}');
    return ExitCodes.usage;
  } on SocketException catch (error) {
    err.writeln('Не вдалося запустити сервер: ${error.message}');
    return ExitCodes.unavailable;
  } on FileSystemException catch (error) {
    err.writeln('Помилка файлу: ${error.message}');
    return ExitCodes.io;
  }
}
