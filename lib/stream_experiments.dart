/// Експерименти з [Stream]: лінивість, помилки, види підписки.
library;

import 'dart:async';

import 'async_repository.dart';
import 'book.dart';

/// Видає [books] по одній з інтервалом [interval].
///
/// На початку тіла викликається [log]: це доводить, що генератор `async*`
/// не виконується до підписки на потік.
Stream<Book> lazyBooks(
  List<Book> books,
  void Function(String message) log, {
  Duration interval = defaultInterval,
}) async* {
  log('тіло генератора почалось');
  for (final book in books) {
    await Future<void>.delayed(interval);
    yield book;
  }
}

/// Збирає назви книг із [source] циклом `await for`.
Future<List<String>> collectTitles(Stream<Book> source) async {
  final titles = <String>[];
  await for (final book in source) {
    titles.add(book.title);
  }
  return titles;
}

/// Потік із помилкою посередині: значення 1, помилка, значення 3.
Stream<int> streamWithMiddleError() {
  final controller = StreamController<int>()
    ..add(1)
    ..addError(StateError('збій у середині потоку'))
    ..add(3);
  unawaited(controller.close());
  return controller.stream;
}

/// Потік одноразової підписки з двох значень (генератор `async*`).
Stream<int> singleSubscriptionStream() async* {
  yield 1;
  yield 2;
}

/// Споживає [source] циклом `await for` і повертає журнал подій.
///
/// Перша ж помилка перериває цикл.
Future<List<String>> consumeWithAwaitFor(Stream<int> source) async {
  final log = <String>[];
  try {
    await for (final value in source) {
      log.add('значення $value');
    }
    log.add('кінець');
  } on StateError catch (error) {
    log.add('виняток: ${error.message}');
  }
  return log;
}

/// Споживає [source] через `listen` із `cancelOnError: false`.
///
/// Підписку збережено й скасовано явно після завершення потоку.
Future<List<String>> consumeWithListen(Stream<int> source) async {
  final log = <String>[];
  final done = Completer<void>();
  final subscription = source.listen(
    (value) => log.add('значення $value'),
    onError: (Object error) => log.add('помилка: $error'),
    onDone: () {
      log.add('кінець');
      done.complete();
    },
    cancelOnError: false,
  );
  await done.future;
  await subscription.cancel();
  return log;
}

/// Підписується на [stream] двічі й повертає, що з цього вийшло.
Future<String> listenTwice(Stream<int> stream) async {
  final first = stream.listen((_) {});
  try {
    final second = stream.listen((_) {});
    await second.cancel();
    return 'обидві підписки вдалися';
  } on StateError catch (error) {
    return 'StateError: ${error.message}';
  } finally {
    await first.cancel();
  }
}
