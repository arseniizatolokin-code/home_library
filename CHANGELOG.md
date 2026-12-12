## 4.0.0

- ЛР4: структура пакета (`lib/src/`, фасад `lib/home_library.dart`),
  `toJson`/`fromJson`, збереження в JSON, потокове читання CSV, команди
  `args`, клієнт Open Library, HTTP-сервіс на shelf, нові тести.
- Зміна: файли з `lib/` переміщено до `lib/src/`; імпортувати слід
  `package:home_library/home_library.dart`.
- Зміна: демонстрації ЛР1–ЛР3 доступні командами `demo` і `async-demo`.

## 3.0.0

- ЛР3: `AsyncRepository`, експерименти з `Future`, `Stream` і `Isolate`,
  модульні тести, лінти `unawaited_futures` і `discarded_futures`.

## 2.0.0

- ЛР2: незмінний `Book`, `Book.fromCsv`, `Book.cached`, запечатаний `Edition`,
  домішка `Downloadable`, `Repository<T>`, розширення `shortAuthor`,
  перелічення `ReadingStatus`.

## 1.0.0

- ЛР1: розбір CSV, перевірка записів (`validateBook`, `parseStrictDate`),
  групування, дати прочитання, аналізатор із суворими режимами.
