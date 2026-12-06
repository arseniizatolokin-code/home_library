/// Команди консольного застосунку.
library;

import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:http/http.dart' as http;

import '../api/book_api.dart';
import '../book.dart';
import '../book_validator.dart';
import '../demo/async_demo.dart';
import '../demo/library_demo.dart';
import '../storage/csv_file.dart';
import '../storage/json_storage.dart';
import 'cli_context.dart';
import 'exit_codes.dart';

/// Назва глобальної опції зі шляхом до файлу даних.
const fileOption = 'file';

/// Скільки помилок розбору друкувати під час імпорту.
const maxPrintedErrors = 5;

/// Кількість рядків у згенерованому CSV за замовчуванням.
const defaultGenerateCount = 1000;

JsonStorage _storageOf(Command<int> command) =>
    JsonStorage(command.globalResults?.option(fileOption) ?? defaultDataPath);

String _describe(Book book) =>
    '${book.label} — ${book.author}, ${book.pages} с., ${book.genre}, '
    '${book.readDate == null ? 'не прочитано' : 'прочитано'}';

/// Додає до [existing] книги з [incoming], яких там ще немає.
///
/// Повертає нові книги й кількість пропущених дублікатів.
({List<Book> merged, int duplicates}) mergeBooks(
  List<Book> existing,
  Iterable<Book> incoming,
) {
  final ids = {for (final book in existing) book.id};
  final merged = [...existing];
  var duplicates = 0;
  for (final book in incoming) {
    if (ids.add(book.id)) {
      merged.add(book);
    } else {
      duplicates++;
    }
  }
  return (merged: merged, duplicates: duplicates);
}

/// Команда `list`: показує книги з файлу з фільтром і сортуванням.
class ListCommand extends Command<int> {
  /// Створює команду з залежностями [_context].
  ListCommand(this._context) {
    argParser
      ..addOption('genre', abbr: 'g', help: 'Показати лише цей жанр.')
      ..addOption(
        'sort',
        abbr: 's',
        allowed: ['title', 'year', 'pages'],
        defaultsTo: 'title',
        help: 'Поле сортування.',
      )
      ..addFlag(
        'unread',
        negatable: false,
        help: 'Показати лише непрочитані книги.',
      );
  }

  final CliContext _context;

  @override
  String get name => 'list';

  @override
  String get description => 'Показує книги з файлу.';

  @override
  Future<int> run() async {
    final results = argResults;
    if (results == null) {
      return ExitCodes.usage;
    }
    final genre = results.option('genre');
    final unread = results.flag('unread');
    final books = [
      for (final book in await _storageOf(this).load())
        if ((genre == null || book.genre == genre) && (!unread || !book.isRead))
          book,
    ];
    switch (results.option('sort')) {
      case 'year':
        books.sort((a, b) => a.year.compareTo(b.year));
      case 'pages':
        books.sort((a, b) => a.pages.compareTo(b.pages));
      default:
        books.sort((a, b) => a.title.compareTo(b.title));
    }
    for (final (index, book) in books.indexed) {
      _context.out.writeln('${index + 1}. ${_describe(book)}');
    }
    _context.out.writeln('Разом: ${books.length}');
    return ExitCodes.ok;
  }
}

/// Команда `add`: додає одну книгу до файлу.
class AddCommand extends Command<int> {
  /// Створює команду з залежностями [_context].
  AddCommand(this._context) {
    argParser
      ..addOption('author', abbr: 'a', help: 'Автор (обов’язково).')
      ..addOption('title', abbr: 't', help: 'Назва (обов’язково).')
      ..addOption('year', abbr: 'y', help: 'Рік видання (обов’язково).')
      ..addOption('pages', abbr: 'p', help: 'Кількість сторінок (обов’язково).')
      ..addOption('genre', abbr: 'g', defaultsTo: 'без жанру', help: 'Жанр.')
      ..addOption('read-date', help: 'Дата прочитання РРРР-ММ-ДД.');
  }

  final CliContext _context;

  @override
  String get name => 'add';

  @override
  String get description => 'Додає книгу до файлу.';

  @override
  Future<int> run() async {
    final results = argResults;
    if (results == null) {
      return ExitCodes.usage;
    }
    final author = results.option('author');
    final title = results.option('title');
    final year = int.tryParse(results.option('year') ?? '');
    final pages = int.tryParse(results.option('pages') ?? '');
    if (author == null || title == null || year == null || pages == null) {
      usageException('потрібні --author, --title, --year і --pages (числа)');
    }
    final Book book;
    try {
      book = Book.fromJson({
        'author': author,
        'title': title,
        'year': year,
        'pages': pages,
        'genre': results.option('genre'),
        'readDate': results.option('read-date'),
      });
    } on FormatException catch (error) {
      _context.err.writeln('Некоректні дані: ${error.message}');
      return ExitCodes.data;
    }
    final problems = validateBook(book, today: _context.clock());
    if (problems.isNotEmpty) {
      _context.err.writeln('Книгу не додано: ${problems.join('; ')}');
      return ExitCodes.data;
    }
    final storage = _storageOf(this);
    final merged = mergeBooks(await storage.load(), [book]);
    if (merged.duplicates > 0) {
      _context.err.writeln('Така книга вже є: ${book.label}');
      return ExitCodes.data;
    }
    await storage.save(merged.merged);
    _context.out.writeln('Додано: ${_describe(book)}');
    return ExitCodes.ok;
  }
}

/// Команда `import`: потоково читає CSV і додає книги до файлу.
class ImportCommand extends Command<int> {
  /// Створює команду з залежностями [_context].
  ImportCommand(this._context) {
    argParser.addOption(
      'csv',
      abbr: 'c',
      mandatory: true,
      help: 'Шлях до CSV-файлу.',
    );
  }

  final CliContext _context;

  @override
  String get name => 'import';

  @override
  String get description => 'Читає CSV рядок за рядком і додає книги.';

  @override
  Future<int> run() async {
    final csvPath = argResults?.option('csv');
    if (csvPath == null) {
      return ExitCodes.usage;
    }
    final books = <Book>[];
    var lines = 0;
    var bad = 0;
    await for (final row in readCsvBooks(csvPath)) {
      lines = row.line;
      final book = row.book;
      if (book == null) {
        bad++;
        if (bad <= maxPrintedErrors) {
          _context.err.writeln('Рядок ${row.line}: ${row.error}');
        }
      } else {
        books.add(book);
      }
    }
    final storage = _storageOf(this);
    final merged = mergeBooks(await storage.load(), books);
    await storage.save(merged.merged);
    _context.out.writeln(
      'Рядків: $lines, книг: ${books.length}, помилок: $bad, '
      'дублікатів: ${merged.duplicates}, у файлі: ${merged.merged.length}',
    );
    return ExitCodes.ok;
  }
}

/// Команда `fetch`: шукає книги в Open Library.
class FetchCommand extends Command<int> {
  /// Створює команду з залежностями [_context].
  FetchCommand(this._context) {
    argParser
      ..addOption('limit', abbr: 'l', defaultsTo: '10', help: 'Скільки книг.')
      ..addFlag(
        'save',
        negatable: false,
        help: 'Додати знайдене до файлу даних.',
      );
  }

  final CliContext _context;

  @override
  String get name => 'fetch';

  @override
  String get description => 'Шукає книги в Open Library: fetch <запит>.';

  @override
  Future<int> run() async {
    final results = argResults;
    if (results == null || results.rest.isEmpty) {
      usageException('вкажіть пошуковий запит: fetch <запит>');
    }
    final limit = int.tryParse(results.option('limit') ?? '');
    if (limit == null || limit < 1) {
      usageException('--limit має бути додатним числом');
    }
    final client = _context.createClient();
    try {
      final found = await BookApiClient(client)
          .search(results.rest.join(' '), limit: limit);
      for (final book in found.books) {
        _context.out.writeln(_describe(book));
      }
      _context.out.writeln(
        'Знайдено: ${found.books.length}, пропущено неповних: '
        '${found.skipped}',
      );
      if (results.flag('save')) {
        final storage = _storageOf(this);
        final merged = mergeBooks(await storage.load(), found.books);
        await storage.save(merged.merged);
        _context.out.writeln('У файлі книг: ${merged.merged.length}');
      }
      return ExitCodes.ok;
    } on SocketException catch (error) {
      _context.err.writeln('Немає з’єднання: ${error.message}');
      return ExitCodes.unavailable;
    } on http.ClientException catch (error) {
      _context.err.writeln('Немає з’єднання: ${error.message}');
      return ExitCodes.unavailable;
    } on ApiException catch (error) {
      _context.err.writeln('Сервер відхилив запит: $error');
      return ExitCodes.protocol;
    } on FormatException catch (error) {
      _context.err.writeln('Некоректна відповідь сервера: ${error.message}');
      return ExitCodes.data;
    } finally {
      client.close();
    }
  }
}

/// Команда `generate`: створює великий CSV для перевірки імпорту.
class GenerateCommand extends Command<int> {
  /// Створює команду з залежностями [_context].
  GenerateCommand(this._context) {
    argParser
      ..addOption(
        'csv',
        abbr: 'c',
        mandatory: true,
        help: 'Куди записати CSV-файл.',
      )
      ..addOption(
        'count',
        abbr: 'n',
        defaultsTo: '$defaultGenerateCount',
        help: 'Кількість рядків.',
      );
  }

  final CliContext _context;

  @override
  String get name => 'generate';

  @override
  String get description => 'Створює CSV із заданою кількістю рядків.';

  @override
  Future<int> run() async {
    final csvPath = argResults?.option('csv');
    final count = int.tryParse(argResults?.option('count') ?? '');
    if (csvPath == null || count == null || count < 1) {
      usageException('--csv і додатне --count обов’язкові');
    }
    await writeSampleCsv(csvPath, count);
    _context.out.writeln('Записано рядків: $count у $csvPath');
    return ExitCodes.ok;
  }
}

/// Команда `demo`: демонстрація лабораторних робіт 1 і 2.
class DemoCommand extends Command<int> {
  @override
  String get name => 'demo';

  @override
  String get description => 'Демонстрація функцій і моделі (ЛР 1–2).';

  @override
  Future<int> run() async {
    runLibraryDemo();
    return ExitCodes.ok;
  }
}

/// Команда `async-demo`: демонстрація Future, Stream та ізолятів.
class AsyncDemoCommand extends Command<int> {
  @override
  String get name => 'async-demo';

  @override
  String get description => 'Демонстрація Future, Stream, Isolate (ЛР 3).';

  @override
  Future<int> run() async {
    await runAsyncDemo();
    return ExitCodes.ok;
  }
}
