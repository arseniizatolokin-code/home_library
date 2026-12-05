/// Важке обчислення та його винесення в окремий ізолят.
library;

import 'dart:async';
import 'dart:isolate';

/// Верхня межа для підрахунку простих чисел у експерименті.
const heavyLimit = 3000000;

/// Період таймера, за яким видно, чи живе головний ізолят.
const tickPeriod = Duration(milliseconds: 50);

/// Глобальна змінна для експерименту з ізолятом.
int globalCounter = 0;

/// Результат обчислення, його тривалість і кількість «тіків» таймера.
typedef HeavyRun = ({int result, Duration elapsed, int ticks});

/// Скільки простих чисел не більше [limit]; синхронне важке обчислення.
int countPrimes(int limit) {
  var count = 0;
  for (var n = 2; n <= limit; n++) {
    if (_isPrime(n)) {
      count++;
    }
  }
  return count;
}

bool _isPrime(int n) {
  for (var divisor = 2; divisor * divisor <= n; divisor++) {
    if (n % divisor == 0) {
      return false;
    }
  }
  return true;
}

/// Те саме, що [countPrimes], але в окремому ізоляті.
Future<int> countPrimesInIsolate(int limit) =>
    Isolate.run(() => countPrimes(limit));

/// Обчислює в головному ізоляті; таймер за цей час не спрацьовує.
Future<HeavyRun> runBlocking(int limit) async {
  var ticks = 0;
  final timer = Timer.periodic(tickPeriod, (_) => ticks++);
  final watch = Stopwatch()..start();
  final result = countPrimes(limit);
  final elapsed = watch.elapsed;
  final seen = ticks;
  timer.cancel();
  return (result: result, elapsed: elapsed, ticks: seen);
}

/// Обчислює в окремому ізоляті; головний ізолят за цей час працює.
Future<HeavyRun> runInIsolate(int limit) async {
  var ticks = 0;
  final timer = Timer.periodic(tickPeriod, (_) => ticks++);
  final watch = Stopwatch()..start();
  final result = await countPrimesInIsolate(limit);
  final elapsed = watch.elapsed;
  final seen = ticks;
  timer.cancel();
  return (result: result, elapsed: elapsed, ticks: seen);
}

/// Збільшує [globalCounter] усередині ізолята.
///
/// Повертає значення в ізоляті та в головному ізоляті після завершення.
Future<({int inIsolate, int inMain})> changeGlobalInIsolate() async {
  globalCounter = 10;
  final inIsolate = await Isolate.run(() {
    globalCounter++;
    return globalCounter;
  });
  return (inIsolate: inIsolate, inMain: globalCounter);
}
