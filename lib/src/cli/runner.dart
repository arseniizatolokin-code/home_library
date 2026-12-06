/// Запуск консольного застосунку: розбір аргументів і коди завершення.
library;

import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:http/http.dart' as http;

import '../storage/json_storage.dart';
import 'cli_context.dart';
import 'commands.dart';
import 'exit_codes.dart';

class _Runner extends CommandRunner<int> {
  _Runner(this._out)
    : super('home_library', 'Домашня бібліотека: JSON, CSV, REST API.') {
    argParser.addOption(
      fileOption,
      abbr: 'f',
      defaultsTo: defaultDataPath,
      help: 'Файл JSON з даними.',
    );
  }

  final StringSink _out;

  @override
  void printUsage() => _out.writeln(usage);
}

/// Виконує команду з [arguments] і повертає код завершення.
///
/// Результат друкується в [out], повідомлення про помилки — в [err].
/// Мережу ([createClient]) і поточну дату ([clock]) можна підмінити.
Future<int> runCli(
  List<String> arguments, {
  required StringSink out,
  required StringSink err,
  http.Client Function()? createClient,
  DateTime Function()? clock,
}) async {
  final context = CliContext(
    out: out,
    err: err,
    createClient: createClient,
    clock: clock,
  );
  final runner = _Runner(out)
    ..addCommand(ListCommand(context))
    ..addCommand(AddCommand(context))
    ..addCommand(ImportCommand(context))
    ..addCommand(FetchCommand(context))
    ..addCommand(GenerateCommand(context))
    ..addCommand(DemoCommand())
    ..addCommand(AsyncDemoCommand());
  try {
    return await runner.run(arguments) ?? ExitCodes.ok;
  } on UsageException catch (error) {
    err
      ..writeln(error.message)
      ..writeln(error.usage);
    return ExitCodes.usage;
  } on FormatException catch (error) {
    err.writeln('Некоректні дані: ${error.message}');
    return ExitCodes.data;
  } on FileSystemException catch (error) {
    err.writeln('Помилка файлу: ${error.message} ${error.path ?? ''}');
    return ExitCodes.io;
  }
}
