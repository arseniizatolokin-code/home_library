/// Експерименти з [Future]: забутий await, час виконання, помилки.
library;

import 'dart:async';

import 'async_repository.dart';
import 'book.dart';

/// Скільки елементів бачить код одразу після `save` без `await` і з ним.
typedef ForgottenAwait = ({int withoutAwait, int withAwait});

/// Час трьох операцій, виконаних послідовно та одночасно.
typedef Timing = ({Duration sequential, Duration parallel});

/// Тривалість однієї операції в експерименті з часом.
const timingDelay = Duration(milliseconds: 500);

/// Показує, що змінюється, якщо забути `await` перед `repo.save`.
///
/// Без `await` код іде далі, поки запис ще не виконано, тому [repo]
/// здається порожнім. Рядок без `await` у цій функції навмисний.
Future<ForgottenAwait> forgottenAwait(
  AsyncRepository<Book> repo,
  Book book,
) async {
  await repo.clear();
  // Навмисна помилка для звіту: збереження без await.
  // ignore: unawaited_futures
  repo.save(book);
  final withoutAwait = repo.length;
  await Future<void>.delayed(repo.delay * 2);

  await repo.clear();
  await repo.save(book);
  final withAwait = repo.length;
  return (withoutAwait: withoutAwait, withAwait: withAwait);
}

/// Вимірює три завантаження по [delay]: спершу послідовно, потім одночасно.
Future<Timing> compareSequentialAndParallel({
  Duration delay = timingDelay,
}) async {
  final repo = AsyncRepository<Book>(delay: delay);

  final sequentialWatch = Stopwatch()..start();
  await repo.load('a');
  await repo.load('b');
  await repo.load('c');
  final sequential = sequentialWatch.elapsed;

  final parallelWatch = Stopwatch()..start();
  await Future.wait([repo.load('a'), repo.load('b'), repo.load('c')]);
  final parallel = parallelWatch.elapsed;

  return (sequential: sequential, parallel: parallel);
}

/// Завантажує всі [ids] через `Future.wait`; якщо одна з операцій
/// завершилась помилкою, повертає опис того, що відомо про результат.
Future<String> failWithFutureWait(
  AsyncRepository<Book> repo,
  List<String> ids,
) async {
  try {
    final books = await Future.wait([for (final id in ids) repo.require(id)]);
    return 'успіх: ${books.length} книг';
  } on NotFoundException catch (error) {
    return 'Future.wait: лише перша помилка ($error); результатів немає';
  }
}

/// Те саме, що [failWithFutureWait], але через розширення `.wait`.
Future<String> failWithWaitExtension(
  AsyncRepository<Book> repo,
  List<String> ids,
) async {
  try {
    final books = await [for (final id in ids) repo.require(id)].wait;
    return 'успіх: ${books.length} книг';
  } on ParallelWaitError<List<Book?>, List<AsyncError?>> catch (error) {
    final titles = error.values.map((book) => book?.title ?? '-').join(', ');
    final problems = [
      for (final (index, failure) in error.errors.indexed)
        if (failure != null) '№$index: ${failure.error}',
    ];
    return '.wait: результати [$titles]; помилки ${problems.join('; ')}';
  }
}

/// Показує, що `try/catch` навколо виклику без `await` не ловить помилку.
///
/// Виклик `repo.require` без `await` навмисний. Щоб помилка не завершила
/// програму, код виконується в [runZonedGuarded], який її перехоплює.
Future<String> uncaughtError(AsyncRepository<Book> repo) {
  final outcome = Completer<String>();
  runZonedGuarded(
    () {
      try {
        // Навмисна помилка для звіту: виклик без await.
        // ignore: discarded_futures
        repo.require('немає');
      } on NotFoundException catch (error) {
        outcome.complete('catch спіймав: $error');
      }
    },
    (error, stackTrace) {
      if (!outcome.isCompleted) {
        outcome.complete('catch не спрацював; помилку отримала зона: $error');
      }
    },
  );
  return outcome.future;
}
