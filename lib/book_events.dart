/// Події предметної області «домашня бібліотека» і джерело цих подій.
library;

import 'dart:async';

import 'book.dart';

/// Вид події з книгою.
enum BookEventType {
  /// Книгу додано до бібліотеки.
  added('додано'),

  /// Книгу прочитано.
  finished('прочитано'),

  /// Книгу видалено з бібліотеки.
  removed('видалено');

  const BookEventType(this.title);

  /// Підпис події для виводу.
  final String title;
}

/// Подія: що сталося ([type]) і з якою книгою ([book]).
typedef BookEvent = ({BookEventType type, Book book});

/// Джерело подій на основі [StreamController].
class LibraryEvents {
  /// Створює джерело подій.
  ///
  /// За замовчуванням потік одноразової підписки: події, додані до першої
  /// підписки, зберігаються й видаються підписникові. Якщо [broadcast]
  /// дорівнює `true`, потік широкомовний: підписників може бути кілька,
  /// але події без підписників губляться.
  LibraryEvents({bool broadcast = false})
    : _controller = broadcast
          ? StreamController<BookEvent>.broadcast()
          : StreamController<BookEvent>();

  final StreamController<BookEvent> _controller;

  /// Потік подій.
  Stream<BookEvent> get stream => _controller.stream;

  /// Додає подію виду [type] про книгу [book].
  void add(BookEventType type, Book book) =>
      _controller.add((type: type, book: book));

  /// Закриває джерело: підписники отримають подію завершення.
  Future<void> close() => _controller.close();
}

/// Назви прочитаних книг із потоку [events], не більше [limit] штук.
Stream<String> finishedTitles(Stream<BookEvent> events, {required int limit}) =>
    events
        .where((event) => event.type == BookEventType.finished)
        .map((event) => event.book.title)
        .take(limit);
