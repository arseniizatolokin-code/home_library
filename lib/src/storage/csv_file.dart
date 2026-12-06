/// Потокове читання та створення великих CSV-файлів.
library;

import 'dart:convert';
import 'dart:io';

import '../book_parser.dart';

/// Один рядок CSV-файлу: номер, розібрана книга або опис помилки.
typedef CsvRow = ({int line, Book? book, String? error});

/// Жанри, що чергуються в згенерованому файлі.
const sampleGenres = ['роман', 'поезія', 'повість', 'драма', 'пригоди'];

/// Читає файл [path] рядок за рядком і розбирає кожен рядок у книгу.
///
/// Файл не завантажується в пам'ять цілком: [File.openRead] віддає шматки
/// байтів, `utf8.decoder` перетворює їх на текст, а [LineSplitter]
/// ділить текст на рядки. Порожні рядки пропускаються.
Stream<CsvRow> readCsvBooks(String path) async* {
  final lines = File(path)
      .openRead()
      .transform(utf8.decoder)
      .transform(const LineSplitter());
  var number = 0;
  await for (final line in lines) {
    number++;
    if (line.trim().isEmpty) {
      continue;
    }
    final result = parseLine(line);
    yield (line: number, book: result.book, error: result.error);
  }
}

/// Створює CSV-файл [path] з [count] коректних рядків для перевірки
/// імпорту великого файлу.
Future<void> writeSampleCsv(String path, int count) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  final sink = file.openWrite();
  try {
    for (var i = 0; i < count; i++) {
      final genre = sampleGenres[i % sampleGenres.length];
      final year = 1900 + i % 120;
      final pages = 50 + i % 900;
      final readDate = i % 3 == 0 ? '2025-03-14' : '';
      sink.writeln('Автор ${i % 500};Книга $i;$year;$pages;$genre;$readDate');
    }
  } finally {
    await sink.close();
  }
}
