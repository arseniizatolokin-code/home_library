import 'package:home_library/home_library.dart';
import 'package:test/test.dart';

void main() {
  group('statusOf', () {
    final today = DateTime(2026, 12, 7);
    Book bookRead(DateTime? date) => Book(
      author: 'Автор',
      title: 'Назва',
      year: 2000,
      pages: 100,
      genre: 'роман',
      readDate: date,
    );

    test('без дати — unread', () {
      expect(statusOf(bookRead(null), today: today), ReadingStatus.unread);
    });

    test('свіжа дата — recent', () {
      expect(
        statusOf(bookRead(DateTime(2026, 10, 1)), today: today),
        ReadingStatus.recent,
      );
    });

    test('стара дата — old', () {
      expect(
        statusOf(bookRead(DateTime(2025, 3, 14)), today: today),
        ReadingStatus.old,
      );
    });
  });
}
