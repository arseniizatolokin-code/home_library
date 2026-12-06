/// Залежності консольного застосунку, які підміняються в тестах.
library;

import 'package:http/http.dart' as http;

/// Усе, що команди беруть ззовні: потоки виведення, мережа та годинник.
class CliContext {
  /// Створює контекст.
  ///
  /// [out] і [err] — призначення звичайного виведення й помилок.
  /// [createClient] створює HTTP-клієнт; за замовчуванням справжній.
  /// [clock] повертає поточну дату; за замовчуванням [DateTime.now].
  CliContext({
    required this.out,
    required this.err,
    http.Client Function()? createClient,
    DateTime Function()? clock,
  }) : createClient = createClient ?? http.Client.new,
       clock = clock ?? DateTime.now;

  /// Куди друкувати результат.
  final StringSink out;

  /// Куди друкувати повідомлення про помилки.
  final StringSink err;

  /// Створює новий HTTP-клієнт; той, хто створив, закриває його.
  final http.Client Function() createClient;

  /// Повертає поточну дату.
  final DateTime Function() clock;
}
