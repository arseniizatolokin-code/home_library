/// Збереження книг у файлі формату JSON.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../book.dart';

/// Шлях до файлу з даними за замовчуванням: `data/library.json`.
final defaultDataPath = p.join('data', 'library.json');

/// Читає книги з JSON-файлу й записує їх назад.
class JsonStorage {
  /// Створює сховище, що працює з файлом за шляхом [path].
  JsonStorage(this.path);

  /// Шлях до файлу.
  final String path;

  /// Завантажує книги з файлу.
  ///
  /// Якщо файлу ще немає, повертає порожній список. Кидає
  /// [FormatException], якщо вміст не є масивом коректних книг.
  Future<List<Book>> load() async {
    final String text;
    try {
      text = await File(path).readAsString();
    } on PathNotFoundException {
      return [];
    }
    final Object? decoded = jsonDecode(text);
    if (decoded is! List<Object?>) {
      throw const FormatException('очікувався масив JSON');
    }
    return [
      for (final item in decoded)
        if (item is Map<String, Object?>)
          Book.fromJson(item)
        else
          throw FormatException('елемент масиву не є об’єктом: $item'),
    ];
  }

  /// Записує [books] у файл, створюючи каталоги на шляху за потреби.
  Future<void> save(List<Book> books) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    const encoder = JsonEncoder.withIndent('  ');
    final text = encoder.convert([for (final book in books) book.toJson()]);
    await file.writeAsString(text);
  }
}
