import 'dart:async';

import 'package:home_library/book.dart';
import 'package:home_library/book_events.dart';
import 'package:home_library/stream_experiments.dart';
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
  group('LibraryEvents', () {
    test('події, додані до підписки, не губляться', () async {
      final events = LibraryEvents()
        ..add(BookEventType.added, kobzar)
        ..add(BookEventType.finished, kobzar)
        ..add(BookEventType.removed, kobzar);
      unawaited(events.close());

      await expectLater(
        events.stream.map((event) => event.type),
        emitsInOrder([
          BookEventType.added,
          BookEventType.finished,
          BookEventType.removed,
          emitsDone,
        ]),
      );
    });

    test('широкомовний потік губить події без підписників', () async {
      final events = LibraryEvents(broadcast: true)
        ..add(BookEventType.added, kobzar);
      final received = <BookEventType>[];
      final subscription = events.stream.listen(
        (event) => received.add(event.type),
      );
      events.add(BookEventType.finished, kobzar);
      await Future<void>.delayed(Duration.zero);
      await subscription.cancel();
      unawaited(events.close());

      expect(received, [BookEventType.finished]);
    });

    test('скасована підписка більше не отримує події', () async {
      final events = LibraryEvents(broadcast: true);
      final received = <BookEventType>[];
      final subscription = events.stream.listen(
        (event) => received.add(event.type),
      );
      events.add(BookEventType.added, kobzar);
      await Future<void>.delayed(Duration.zero);
      await subscription.cancel();
      events.add(BookEventType.removed, kobzar);
      await Future<void>.delayed(Duration.zero);
      unawaited(events.close());

      expect(received, [BookEventType.added]);
    });

    test('конвеєр where-map-take залишає назви прочитаних книг', () async {
      final events = LibraryEvents()
        ..add(BookEventType.added, kobzar)
        ..add(BookEventType.finished, kobzar)
        ..add(BookEventType.finished, tigrolovy)
        ..add(BookEventType.finished, kobzar);
      unawaited(events.close());

      await expectLater(
        finishedTitles(events.stream, limit: 2),
        emitsInOrder(['Кобзар', 'Тигролови', emitsDone]),
      );
    });
  });

  group('види підписки', () {
    test('потік одноразової підписки не приймає другого підписника', () async {
      final text = await listenTwice(singleSubscriptionStream());
      expect(text, startsWith('StateError'));
    });

    test('широкомовний потік приймає двох підписників', () async {
      final stream = singleSubscriptionStream().asBroadcastStream();
      expect(await listenTwice(stream), 'обидві підписки вдалися');
    });
  });

  group('генератор async*', () {
    test('лінивий: тіло не виконується до підписки', () async {
      final log = <String>[];
      final stream = lazyBooks([kobzar], log.add, interval: Duration.zero);
      expect(log, isEmpty);

      final titles = await collectTitles(stream);

      expect(log, ['тіло генератора почалось']);
      expect(titles, ['Кобзар']);
    });
  });

  group('помилка всередині потоку', () {
    test('await for зупиняється на першій помилці', () async {
      final log = await consumeWithAwaitFor(streamWithMiddleError());
      expect(log, ['значення 1', 'виняток: збій у середині потоку']);
    });

    test('listen з cancelOnError: false читає потік до кінця', () async {
      final log = await consumeWithListen(streamWithMiddleError());
      expect(log, [
        'значення 1',
        'помилка: Bad state: збій у середині потоку',
        'значення 3',
        'кінець',
      ]);
    });
  });
}
