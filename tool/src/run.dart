import 'dart:io';

/// Runs a program in [directory], relative to the root of the repository, and throws if it fails.
Future<void> run(String program, List<String> arguments, {String directory = '.'}) async {
  stdout.writeln('> $directory: $program ${arguments.join(' ')}');
  final process = await Process.start(
    program,
    arguments,
    workingDirectory: directory,
    mode: ProcessStartMode.inheritStdio,
    runInShell: Platform.isWindows,
  );
  final code = await process.exitCode;
  if (code != 0) throw ProcessException(program, arguments, 'Failed in $directory', code);
}

/// Runs [body] from the root of the repository, wherever the script was called.
Future<void> runScript(Future<void> Function() body) async {
  Directory.current = File.fromUri(Platform.script).parent.parent;
  try {
    await body();
  } on Object catch (error) {
    stderr.writeln(error);
    exitCode = 1;
  }
}
