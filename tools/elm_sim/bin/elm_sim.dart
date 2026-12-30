import 'dart:convert';
import 'dart:io';

import 'package:obd_core/sim.dart';

/// Simulador de ELM327 por TCP.
///
///   dart run elm_sim [--port 35000] [--latency 150] [--sem-ignicao]
///
/// No celular: `adb reverse tcp:35000 tcp:35000` e, no app, Wi-Fi 127.0.0.1:35000.
Future<void> main(List<String> args) async {
  final port = int.parse(_option(args, '--port') ?? '35000');
  final latency = int.parse(_option(args, '--latency') ?? '150');
  final ignition = !args.contains('--sem-ignicao');

  final server = await ServerSocket.bind(InternetAddress.anyIPv4, port);
  stdout.writeln('ELM327 simulado em 0.0.0.0:$port (latência ${latency} ms, ignição ${ignition ? 'ligada' : 'desligada'})');
  stdout.writeln('Celular por USB: adb reverse tcp:$port tcp:$port  →  no app, Wi-Fi 127.0.0.1:$port');

  await for (final client in server) {
    final peer = '${client.remoteAddress.address}:${client.remotePort}';
    stdout.writeln('[+] $peer');
    final emulator = ElmEmulator(ignitionOn: ignition);
    final pending = StringBuffer();
    var queue = Future<void>.value();
    client.listen(
      (bytes) {
        for (final char in latin1.decode(bytes).split('')) {
          if (char != '\r') {
            pending.write(char);
            continue;
          }
          final command = pending.toString().trim();
          pending.clear();
          queue = queue.then((_) async {
            final c = command.toUpperCase();
            await Future<void>.delayed(Duration(milliseconds: c.startsWith('AT') ? 20 : latency));
            final answer = emulator.handle(command);
            stdout.writeln('  $command → ${answer.replaceAll(RegExp(r'[\r\n]+'), ' | ')}');
            client.add(latin1.encode(answer));
          });
        }
      },
      onDone: () => stdout.writeln('[-] $peer'),
      onError: (Object e) => stdout.writeln('[!] $peer $e'),
    );
  }
}

String? _option(List<String> args, String name) {
  final index = args.indexOf(name);
  return index >= 0 && index + 1 < args.length ? args[index + 1] : null;
}
