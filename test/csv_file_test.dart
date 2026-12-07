import 'dart:io';

import 'package:home_library/home_library.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('потокове читання CSV', () {
    final dir = Directory.systemTemp.createTempSync('home_library_csv_');

    tearDownAll(() => dir.deleteSync(recursive: true));

    test('рядки нумеруються, помилки не зупиняють читання', () async {
      final path = p.join(dir.path, 'small.csv');
      File(path).writeAsStringSync(
        'Тарас Шевченко;Кобзар;1840;320;поезія;2025-03-14\n'
        '\n'
        'поламаний рядок\n'
        'Іван Багряний;Тигролови;1944;352;пригоди;\n',
      );

      final rows = await readCsvBooks(path).toList();

      expect(rows.map((row) => row.line), [1, 3, 4]);
      expect(rows.map((row) => row.book != null), [true, false, true]);
      expect(rows[1].error, isNotNull);
    });

    test('згенерований файл читається повністю й без помилок', () async {
      final path = p.join(dir.path, 'nested', 'big.csv');
      await writeSampleCsv(path, 2500);

      var books = 0;
      var errors = 0;
      await for (final row in readCsvBooks(path)) {
        if (row.book == null) {
          errors++;
        } else {
          books++;
        }
      }

      expect(books, 2500);
      expect(errors, 0);
    });
  });
}
