import 'package:home_library/home_library.dart';
import 'package:test/test.dart';

void main() {
  group('важке обчислення', () {
    test('countPrimes рахує прості числа', () {
      expect(countPrimes(100), 25);
    });

    test('Isolate.run повертає той самий результат', () async {
      expect(await countPrimesInIsolate(1000), countPrimes(1000));
    });

    test('зміна глобальної змінної в ізоляті не видна в головному', () async {
      final result = await changeGlobalInIsolate();
      expect(result.inIsolate, 1);
      expect(result.inMain, 10);
    });
  });
}
