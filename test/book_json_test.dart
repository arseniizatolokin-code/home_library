import 'package:home_library/home_library.dart';
import 'package:test/test.dart';

void main() {
  group('Book JSON', () {
    final book = Book(
      author: 'Тарас Шевченко',
      title: 'Кобзар',
      year: 1840,
      pages: 320,
      genre: 'поезія',
      readDate: DateTime(2025, 3, 14),
    );

    test('toJson записує дату як рядок РРРР-ММ-ДД', () {
      final json = book.toJson();
      expect(json['readDate'], '2025-03-14');
      expect(json['year'], 1840);
    });

    test('fromJson(toJson) зберігає всі поля', () {
      expect(Book.fromJson(book.toJson()).toJson(), book.toJson());
    });

    test('рівність за id: інший обсяг не робить книгу іншою', () {
      final other = Book(
        author: book.author,
        title: book.title,
        year: book.year,
        pages: 400,
        genre: book.genre,
      );
      expect(other, book);
      expect({book, other}, hasLength(1));
    });

    test('дата прочитання необов’язкова', () {
      final json = book.toJson()..['readDate'] = null;
      expect(Book.fromJson(json).readDate, isNull);
    });

    test('неправильний тип поля дає FormatException з назвою поля', () {
      final json = book.toJson()..['year'] = '1840';
      expect(
        () => Book.fromJson(json),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('"year"'),
          ),
        ),
      );
    });

    test('відсутнє поле дає FormatException', () {
      final json = book.toJson()..remove('title');
      expect(() => Book.fromJson(json), throwsFormatException);
    });

    test('некоректна дата дає FormatException', () {
      final json = book.toJson()..['readDate'] = '2025-13-45';
      expect(() => Book.fromJson(json), throwsFormatException);
    });
  });
}
