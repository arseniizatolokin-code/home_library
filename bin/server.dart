import 'dart:io';

import 'package:home_library/home_library.dart';

Future<void> main(List<String> arguments) async {
  exitCode = await runServer(arguments, out: stdout, err: stderr);
}
