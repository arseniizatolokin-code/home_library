import 'dart:io';

import 'package:home_library/home_library.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('JsonStorage', () {
    final dir = Directory.systemTemp.createTempSync('home_library_');
    final path = p.join(dir.path, 'data', 'library.json');
    final storage = JsonStorage(path);
    const book = Book(
      author: 'Іван Багряний',
      title: 'Тигролови',
      year: 1944,
      pages: 352,
      genre: 'пригоди',
    );

    tearDownAll(() => dir.deleteSync(recursive: true));

    test('відсутній файл дає порожній список', () async {
      expect(await storage.load(), isEmpty);
    });

    test('save створює каталоги, а load повертає ті самі книги', () async {
      await storage.save([book]);
      expect(File(path).existsSync(), isTrue);
      expect(await storage.load(), [book]);
    });

    test('вміст, що не є масивом, дає FormatException', () async {
      final broken = p.join(dir.path, 'broken.json');
      File(broken).writeAsStringSync('{"a": 1}');
      await expectLater(JsonStorage(broken).load(), throwsFormatException);
    });
  });
}
