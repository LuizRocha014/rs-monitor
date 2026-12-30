import 'package:obd_core/obd_core.dart';
import 'package:obd_core/sim.dart';
import 'package:test/test.dart';

ElmResponse _r(String command, String raw) => ElmResponse.parse(command, raw);

void main() {
  group('decoders', () {
    test('rotação, velocidade, temperaturas, porcentagens, avanço e tensão', () {
      expect(Pids.rpm.decode!([0x1A, 0xF8]), 1726);
      expect(Pids.speed.decode!([0x57]), 87);
      expect(Pids.coolant.decode!([0x84]), 92);
      expect(Pids.intake.decode!([0x4A]), 34);
      expect(Pids.throttle.decode!([0xFF]), 100);
      expect(Pids.load.decode!([0x00]), 0);
      expect(Pids.timing.decode!([0xA5]), 18.5);
      expect(Pids.ecuVoltage.decode!([0x31, 0x2E]), closeTo(12.59, 0.001));
    });

    test('máscara de suportados', () {
      // BE 1F A8 13 → 01,03,04,05,06,07,0C,0D,0E,0F,10,11,13,15,1C,1F,20
      final supported = parseSupportedMask([0xBE, 0x1F, 0xA8, 0x13], 0);
      expect(supported, containsAll([0x01, 0x03, 0x04, 0x05, 0x0C, 0x0D, 0x11, 0x1C, 0x20]));
      expect(supported, isNot(contains(0x02)));
    });

    test('ATRV', () {
      expect(parseVoltage(_r('ATRV', '12.4V\r')), 12.4);
      expect(parseVoltage(_r('ATRV', '?\r')), isNull);
    });
  });

  group('ElmResponse', () {
    test('ignora eco, SEARCHING e espaços', () {
      final r = _r('010C', '010C\rSEARCHING...\r41 0C 1A F8\r\r');
      expect(r.ok, isTrue);
      expect(r.frames, [
        [0x41, 0x0C, 0x1A, 0xF8],
      ]);
    });

    test('erros viram valor, não exceção', () {
      expect(_r('0142', 'NO DATA\r').error, ElmError.noData);
      expect(_r('0100', 'SEARCHING...\rUNABLE TO CONNECT\r').error, ElmError.unableToConnect);
      expect(_r('XX', '?\r').error, ElmError.unknownCommand);
      expect(_r('0100', 'BUS INIT: ...ERROR\r').error, ElmError.busInit);
      expect(_r('010C', 'STOPPED\r').error, ElmError.stopped);
    });

    test('junta ISO-TP e corta o enchimento', () {
      final r = _r('010C0D0B110405', '00E\r0:410C1AF80D57\r1:0B44113B046800\r2:00000000000000\r');
      expect(r.frames.single, [0x41, 0x0C, 0x1A, 0xF8, 0x0D, 0x57, 0x0B, 0x44, 0x11, 0x3B, 0x04, 0x68, 0x00, 0x00]);
    });
  });

  group('modo 01', () {
    test('multi-PID', () {
      final r = _r('010C0D0B', '41 0C 1A F8 0D 57 0B 44\r');
      final parsed = parseMode01(r, {0x0C: 2, 0x0D: 1, 0x0B: 1});
      expect(parsed[0x0C], [0x1A, 0xF8]);
      expect(parsed[0x0D], [0x57]);
      expect(parsed[0x0B], [0x44]);
    });

    test('resposta parcial: só o que veio completo', () {
      final parsed = parseMode01(_r('010C0D', '41 0C 1A\r'), {0x0C: 2, 0x0D: 1});
      expect(parsed, isEmpty);
    });

    test('resposta de outro PID é ignorada', () {
      expect(parseMode01(_r('010C', '41 0D 57\r'), {0x0C: 2}), isEmpty);
    });
  });

  group('falhas', () {
    test('decodifica letra e dígitos', () {
      expect(decodeDtc(0x03, 0x40), 'P0340');
      expect(decodeDtc(0x01, 0x71), 'P0171');
      expect(decodeDtc(0xC1, 0x00), 'U0100');
      expect(decodeDtc(0x41, 0x23), 'C0123');
    });

    test('CAN com contagem', () {
      expect(parseDtcCodes(_r('03', '43 02 03 40 01 71\r'), 0x43), ['P0340', 'P0171']);
      expect(parseDtcCodes(_r('03', '43 00\r'), 0x43), isEmpty);
    });

    test('protocolos antigos: 3 pares por linha, com 0000', () {
      expect(parseDtcCodes(_r('03', '43 03 40 01 71 00 00\r'), 0x43), ['P0340', 'P0171']);
    });

    test('NO DATA = nenhum código', () {
      expect(parseDtcCodes(_r('07', 'NO DATA\r'), 0x47), isEmpty);
    });

    test('descrições', () {
      expect(describeDtc('P0340'), contains('comando'));
      expect(describeDtc('P1234'), 'Código específico do fabricante');
    });
  });

  group('agendador', () {
    /// Simula [seconds] de leitura com cada pedido levando [requestMs].
    PollScheduler run(PollScheduler s, {required int requestMs, int seconds = 20, int start = 0}) {
      var now = start;
      final end = start + seconds * 1000;
      while (now < end) {
        final d = s.next(now);
        if (d.batch.isEmpty) {
          now += d.waitMs;
          continue;
        }
        now += requestMs;
        s.onRequestDone(requestMs, 1);
        for (final def in d.batch) {
          s.onResult(def, now, value: 1);
        }
      }
      return s;
    }

    test('com folga, cada sensor chega perto da taxa-alvo', () {
      final s = PollScheduler()..setProfile(ReadProfile.dashboard, 0);
      run(s, requestMs: 40);
      final st = s.statuses(20000);
      expect(st['rpm']!.realHz, closeTo(5, 0.6));
      expect(st['coolant']!.realHz, closeTo(1, 0.3));
      expect(st['battery']!.realHz, closeTo(0.2, 0.25));
    });

    test('sem folga, todos encolhem e ninguém fica parado', () {
      final s = PollScheduler()..setProfile(ReadProfile.dashboard, 0);
      run(s, requestMs: 200); // ~5 respostas/s para ~19,7 desejadas
      final st = s.statuses(20000);
      expect(s.totalHz(20000), closeTo(5, 0.6));
      for (final key in ['rpm', 'speed', 'map', 'throttle', 'coolant', 'intake', 'timing', 'load']) {
        expect(st[key]!.realHz, greaterThan(0.1), reason: key);
      }
      expect(st['rpm']!.realHz, greaterThan(st['coolant']!.realHz));
    });

    test('perfil Performance lê só velocidade e rotação', () {
      final s = PollScheduler()..setProfile(ReadProfile.performance, 0);
      run(s, requestMs: 100);
      final st = s.statuses(20000);
      expect(st['speed']!.realHz, greaterThan(6));
      expect(st['map']!.realHz, 0);
    });

    test('3 NO DATA seguidos tiram o PID da rotação', () {
      final s = PollScheduler()..setProfile(ReadProfile.dashboard, 0);
      for (var i = 0; i < 3; i++) {
        s.onResult(Pids.intake, i * 100, noData: true);
      }
      expect(s.statuses(400)['intake']!.freshness, SensorFreshness.unsupported);
    });

    test('leitura velha fica atrasada', () {
      final s = PollScheduler()..setProfile(ReadProfile.dashboard, 0);
      s.onResult(Pids.intake, 1000, value: 34);
      expect(s.statuses(1500)['intake']!.freshness, SensorFreshness.fresh);
      expect(s.statuses(5000)['intake']!.freshness, SensorFreshness.stale);
      expect(s.statuses(12000)['intake']!.freshness, SensorFreshness.noData);
    });
  });

  group('performance', () {
    test('0–100 interpolado', () {
      final d = PerfDetector(PerfKind.zeroTo100)..arm();
      d.feed(0, 0);
      // Aceleração constante: 100 km/h em 8000 ms a partir de t = 1000.
      for (var t = 1100; t <= 10000; t += 200) {
        d.feed((t - 1000) / 80, t);
        if (d.state == PerfState.finished) break;
      }
      expect(d.state, PerfState.finished);
      expect(d.result!.durationMs, closeTo(8000, 30));
    });

    test('400 m por integração', () {
      final d = PerfDetector(PerfKind.quarter400m)..arm();
      d.feed(0, 0);
      // 0 a 144 km/h (40 m/s) em 10 s: 400 m em 10 s pela fórmula a·t²/2 com a = 8 m/s².
      for (var t = 100; t <= 20000; t += 100) {
        d.feed(t / 1000 * 8 * 3.6, t);
        if (d.state == PerfState.finished) break;
      }
      expect(d.state, PerfState.finished);
      expect(d.result!.durationMs, closeTo(10000, 120));
    });

    test('buraco nas leituras invalida', () {
      final d = PerfDetector(PerfKind.zeroTo100)..arm();
      d.feed(0, 0);
      d.feed(5, 200);
      d.feed(10, 400);
      d.feed(30, 2000);
      expect(d.state, PerfState.invalid);
    });

    test('60–120', () {
      final d = PerfDetector(PerfKind.sixtyTo120)..arm();
      for (var t = 0; t <= 20000; t += 250) {
        d.feed(40 + t / 100, t); // 10 km/h por segundo
        if (d.state == PerfState.finished) break;
      }
      expect(d.result!.durationMs, closeTo(6000, 30));
    });
  });

  group('luzes de troca', () {
    test('acendem nos últimos 2500 rpm', () {
      expect(litSegments(3000, redline: 6500), 0);
      expect(litSegments(5250, redline: 6500), 5);
      expect(litSegments(6600, redline: 6500), 10);
    });

    test('extrapolação limitada', () {
      final samples = [(tMs: 0, value: 3000.0), (tMs: 200, value: 3400.0)];
      expect(extrapolate(samples, 300), 3600);
      expect(extrapolate(samples, 1000), 3700); // no máximo 150 ms à frente
    });
  });

  group('emulador + cliente', () {
    test('emulador responde multi-PID com ISO-TP', () {
      final emu = ElmEmulator();
      emu.handle('ATE0');
      emu.handle('ATS0');
      final out = emu.handle('010C0D0B110405');
      expect(out, contains('0:410C'));
      final r = _r('010C0D0B110405', out.replaceAll('>', ''));
      final parsed = parseMode01(r, {0x0C: 2, 0x0D: 1, 0x0B: 1, 0x11: 1, 0x04: 1, 0x05: 1});
      expect(parsed.keys, containsAll([0x0C, 0x0D, 0x0B, 0x11, 0x04, 0x05]));
    });

    test('conecta, lê sensores e falhas pelo simulador', () async {
      final client = ObdClient();
      client.setProfile('teste', ReadProfile.dashboard);
      await client.start(() => SimulatedTransport(baseLatencyMs: 15, perPidLatencyMs: 2));

      await client.statusStream.firstWhere((s) => s.phase == ConnectionPhase.reading).timeout(const Duration(seconds: 10));
      final info = client.status.info!;
      expect(info.protocol, contains('CAN'));
      expect(info.multiPid, isTrue);
      expect(info.supportedPids, containsAll([0x0C, 0x0D, 0x52]));
      expect(info.supportedPids, isNot(contains(0x42)));

      await client.readings.firstWhere((r) => r.def == Pids.rpm).timeout(const Duration(seconds: 5));
      final report = await client.readDtcs().timeout(const Duration(seconds: 10));
      expect(report.milOn, isTrue);
      expect(report.codes.map((c) => '${c.code}:${c.status.name}'), ['P0340:confirmed', 'P0171:pending']);

      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(client.snapshot['ecuVoltage']!.freshness, SensorFreshness.unsupported);
      expect(client.snapshot['coolant']!.value, closeTo(92, 2));
      await client.dispose();
    });

    test('ignição desligada → SemECU', () async {
      final client = ObdClient();
      await client.start(() => SimulatedTransport(emulator: ElmEmulator(ignitionOn: false), baseLatencyMs: 5));
      await client.statusStream.firstWhere((s) => s.phase == ConnectionPhase.noEcu).timeout(const Duration(seconds: 10));
      await client.dispose();
    });

    test('reproduz um log gravado', () async {
      final client = ObdClient();
      client.setProfile('teste', ReadProfile.dashboard);
      final log = [
        '> ATZ', r'< ELM327 v1.5\r',
        '> 0100', r'< 41 00 08 18 80 00\r',
        '> ATDP', r'< ISO 9141-2\r',
        '> ATRV', r'< 12.3V\r',
        '> 010C1', r'< 41 0C 0D 48\r',
        '> 010D1', r'< 41 0D 00\r',
        '> 01051', r'< 41 05 7B\r',
        '> 01111', r'< 41 11 05\r',
      ];
      await client.start(() => ReplayTransport(log));
      final reading = await client.readings.firstWhere((r) => r.def == Pids.rpm).timeout(const Duration(seconds: 10));
      expect(reading.value, 850);
      expect(client.status.info!.multiPid, isFalse);
      await client.dispose();
    });
  });

  test('TelemetryBuffer guarda e recorta', () {
    final b = TelemetryBuffer(keepMs: 1000);
    for (var t = 0; t <= 3000; t += 100) {
      b.add(Reading(Pids.rpm, t.toDouble(), t));
    }
    expect(b.series('rpm', fromMs: 0).first.tMs, 2000);
    expect(b.last('rpm', 2).map((s) => s.tMs), [2900, 3000]);
  });
}
