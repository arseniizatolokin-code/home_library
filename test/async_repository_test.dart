import 'package:home_library/async_experiments.dart';
import 'package:home_library/async_repository.dart';
import 'package:home_library/book.dart';
import 'package:test/test.dart';

/// Книга для тестів.
const kobzar = Book(
  author: 'Тарас Шевченко',
  title: 'Кобзар',
  year: 1840,
  pages: 320,
  genre: 'поезія',
);

/// Друга книга для тестів.
const tigrolovy = Book(
  author: 'Іван Багряний',
  title: 'Тигролови',
  year: 1944,
  pages: 352,
  genre: 'пригоди',
);

void main() {
  group('AsyncRepository', () {
    final repo = AsyncRepository<Book>(delay: Duration.zero);

    setUp(() async {
      await repo.clear();
      await repo.save(kobzar);
      await repo.save(tigrolovy);
    });

    test('load повертає збережену книгу', () async {
      expect(await repo.load(kobzar.id), kobzar);
    });

    test('load повертає null для невідомого id', () async {
      expect(await repo.load('немає'), isNull);
    });

    test('delete видаляє книгу й повідомляє, чи вона була', () async {
      expect(await repo.delete(kobzar.id), isTrue);
      expect(await repo.load(kobzar.id), isNull);
      expect(await repo.delete(kobzar.id), isFalse);
    });

    test('require кидає NotFoundException для невідомого id', () async {
      await expectLater(
        repo.require('немає'),
        throwsA(isA<NotFoundException>()),
      );
    });

    test('watchAll видає книги в порядку збереження', () async {
      await expectLater(
        repo.watchAll(interval: Duration.zero).map((book) => book.title),
        emitsInOrder(['Кобзар', 'Тигролови', emitsDone]),
      );
    });
  });

  group('помилка в одній з операцій групи', () {
    final repo = AsyncRepository<Book>(delay: Duration.zero);
    final ids = [kobzar.id, 'немає', tigrolovy.id];

    setUp(() async {
      await repo.clear();
      await repo.save(kobzar);
      await repo.save(tigrolovy);
    });

    test('Future.wait повідомляє лише про першу помилку', () async {
      final text = await failWithFutureWait(repo, ids);
      expect(text, contains('NotFoundException'));
      expect(text, contains('результатів немає'));
    });

    test('.wait зберігає результати та помилки кожної операції', () async {
      final text = await failWithWaitExtension(repo, ids);
      expect(text, contains('[Кобзар, -, Тигролови]'));
      expect(text, contains('№1'));
    });
  });

  group('час виконання та await', () {
    test('одночасне виконання швидше за послідовне', () async {
      final timing = await compareSequentialAndParallel(
        delay: const Duration(milliseconds: 100),
      );
      expect(timing.parallel, lessThan(timing.sequential));
    });

    test('без await запис ще не виконано', () async {
      final repo = AsyncRepository<Book>(
        delay: const Duration(milliseconds: 10),
      );
      final result = await forgottenAwait(repo, kobzar);
      expect(result, (withoutAwait: 0, withAwait: 1));
    });

    test('catch навколо виклику без await не ловить помилку', () async {
      final repo = AsyncRepository<Book>(delay: Duration.zero);
      final text = await uncaughtError(repo);
      expect(text, startsWith('catch не спрацював'));
    });
  });
}
