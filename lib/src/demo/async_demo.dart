/// Демонстрація Future, Stream та ізолятів (лабораторна робота 3).
library;

import 'dart:async';

import '../async_experiments.dart';
import '../async_repository.dart';
import '../book_events.dart';
import '../book_parser.dart';
import '../heavy_work.dart';
import '../sample_data.dart';
import '../stream_experiments.dart';

/// Скільки книг беремо з вхідних даних для демонстрації.
const demoBooks = 3;

String _ms(Duration duration) => '${duration.inMilliseconds} мс';

/// Виконує демонстрацію лабораторної роботи 3 та друкує результат.
Future<void> runAsyncDemo() async {
  final books = rawBooks
      .map(parseLine)
      .map((result) => result.book)
      .nonNulls
      .take(demoBooks)
      .toList();
  final repo = AsyncRepository<Book>(delay: const Duration(milliseconds: 50));
  for (final book in books) {
    await repo.save(book);
  }

  print('--- Забутий await ---');
  final forgotten = await forgottenAwait(repo, books.first);
  print('Без await: у сховищі ${forgotten.withoutAwait}');
  print('З await: у сховищі ${forgotten.withAwait}');

  print('--- Послідовно й одночасно ---');
  final timing = await compareSequentialAndParallel();
  print('Послідовно: ${_ms(timing.sequential)}');
  print('Одночасно: ${_ms(timing.parallel)}');

  print('--- Помилка в одній з трьох операцій ---');
  await repo.clear();
  for (final book in books) {
    await repo.save(book);
  }
  final ids = [books[0].id, 'немає', books[2].id];
  print(await failWithFutureWait(repo, ids));
  print(await failWithWaitExtension(repo, ids));

  print('--- Помилка без await ---');
  print(await uncaughtError(repo));

  print('--- Генератор async* і await for ---');
  final titles = await collectTitles(repo.watchAll());
  print('Назви: ${titles.join(', ')}');

  print('--- Лінивість генератора ---');
  final lazy = lazyBooks(books, print);
  print('Потік створено, підписки ще немає');
  final count = (await collectTitles(lazy)).length;
  print('Після підписки отримано книг: $count');

  print('--- StreamController: події до підписки ---');
  final events = LibraryEvents()
    ..add(BookEventType.added, books[0])
    ..add(BookEventType.finished, books[0])
    ..add(BookEventType.removed, books[1]);
  unawaited(events.close());
  final subscription = events.stream.listen(
    (event) => print('${event.type.title}: ${event.book.title}'),
  );
  await subscription.asFuture<void>();
  await subscription.cancel();

  print('--- Помилка в середині потоку ---');
  print('await for: ${await consumeWithAwaitFor(streamWithMiddleError())}');
  print('listen: ${await consumeWithListen(streamWithMiddleError())}');

  print('--- Одноразовий і широкомовний потік ---');
  print('одноразовий: ${await listenTwice(singleSubscriptionStream())}');
  print(
    'широкомовний: '
    '${await listenTwice(singleSubscriptionStream().asBroadcastStream())}',
  );

  print('--- Конвеєр where-map-take ---');
  final pipeline = LibraryEvents()
    ..add(BookEventType.added, books[0])
    ..add(BookEventType.finished, books[0])
    ..add(BookEventType.finished, books[1])
    ..add(BookEventType.finished, books[2]);
  unawaited(pipeline.close());
  print(await finishedTitles(pipeline.stream, limit: 2).toList());

  print('--- Ізолят ---');
  final blocking = await runBlocking(heavyLimit);
  print(
    'У головному ізоляті: ${blocking.result} простих, '
    '${_ms(blocking.elapsed)}, тіків таймера: ${blocking.ticks}',
  );
  final isolated = await runInIsolate(heavyLimit);
  print(
    'В Isolate.run: ${isolated.result} простих, '
    '${_ms(isolated.elapsed)}, тіків таймера: ${isolated.ticks}',
  );

  print('--- Глобальна змінна та ізолят ---');
  final global = await changeGlobalInIsolate();
  print('В ізоляті: ${global.inIsolate}, у головному: ${global.inMain}');
}
