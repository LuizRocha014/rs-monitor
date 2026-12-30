import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'dtc.dart';
import 'elm_response.dart';
import 'elm_session.dart';
import 'hex.dart';
import 'mode01.dart';
import 'model.dart';
import 'pids.dart';
import 'scheduler.dart';
import 'transport.dart';

/// Dono da conexão com o ELM327: conecta, inicializa, lê em laço conforme o agendador,
/// reconecta sozinho e publica o estado. Telas, gravador, performance e Android Auto só assinam.
class ObdClient {
  ObdClient({PollScheduler? scheduler, this.rawLogLimit = 400}) : scheduler = scheduler ?? PollScheduler() {
    _clock.start();
  }

  static const _backoffSeconds = [1, 2, 5, 10];

  final PollScheduler scheduler;
  final int rawLogLimit;

  final _clock = Stopwatch();
  final _statusController = StreamController<ConnectionStatus>.broadcast();
  final _readingsController = StreamController<Reading>.broadcast();
  final _snapshotController = StreamController<VehicleSnapshot>.broadcast();
  final _rawController = StreamController<String>.broadcast();
  final _rawLog = ListQueue<String>();
  final _consumers = <Object, ReadProfile>{};
  final _wake = _Wake();

  ConnectionStatus _status = const ConnectionStatus(ConnectionPhase.disconnected);
  Transport Function()? _factory;
  ElmSession? _session;
  ElmInfo? _info;
  bool _running = false;
  Future<void>? _loop;
  Timer? _ticker;
  Completer<DtcReport>? _dtcRequest;
  late VehicleSnapshot _snapshot = _buildSnapshot();

  int get nowMs => _clock.elapsedMilliseconds;

  ConnectionStatus get status => _status;

  VehicleSnapshot get snapshot => _snapshot;

  bool get isRunning => _running;

  Stream<ConnectionStatus> get statusStream => _statusController.stream;

  Stream<Reading> get readings => _readingsController.stream;

  Stream<VehicleSnapshot> get snapshots => _snapshotController.stream;

  /// Tráfego bruto com o adaptador ("> 010C" / "< 410C1AF8").
  Stream<String> get rawStream => _rawController.stream;

  List<String> get rawLog => List.unmodifiable(_rawLog);

  ReadProfile get effectiveProfile =>
      _consumers.values.fold(ReadProfile.idle, (best, p) => p.index > best.index ? p : best);

  /// Começa a conectar e manter a conexão. [factory] cria um transporte novo a cada tentativa.
  Future<void> start(Transport Function() factory) async {
    await stop();
    _factory = factory;
    _running = true;
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => _emitSnapshot());
    _loop = _run();
  }

  Future<void> stop() async {
    if (!_running) return;
    _running = false;
    _wake.signal();
    await _session?.close();
    await _loop;
    _loop = null;
    _ticker?.cancel();
    _ticker = null;
    _failDtcRequest(StateError('Conexão encerrada'));
    _setStatus(ConnectionPhase.disconnected, message: 'Desconectado');
  }

  /// [consumer] passa a precisar de [profile]; nulo = não precisa mais.
  void setProfile(Object consumer, ReadProfile? profile) {
    if (profile == null || profile == ReadProfile.idle) {
      _consumers.remove(consumer);
    } else {
      _consumers[consumer] = profile;
    }
    _wake.signal();
  }

  /// Sensores escolhidos para os cards do Painel: passam a ser lidos nos perfis Painel e Telemetria.
  void setDashboardSensors(List<String> keys) {
    scheduler.updateRates(ReadProfile.dashboard, dashboardRates(keys), nowMs);
    scheduler.updateRates(ReadProfile.telemetry, dashboardRates(keys, telemetry: true), nowMs);
    _wake.signal();
  }

  /// Pausa as leituras, lê os modos 0101/03/07/0A e retoma.
  Future<DtcReport> readDtcs() {
    if (!_status.phase.isConnected) {
      return Future.error(StateError('Sem conexão com a ECU'));
    }
    final request = _dtcRequest ??= Completer<DtcReport>();
    _wake.signal();
    return request.future;
  }

  Future<void> dispose() async {
    await stop();
    // Sem await: o close() de um broadcast espera todo ouvinte receber o "fim", e um ouvinte pausado nunca recebe.
    for (final controller in <StreamController<Object>>[_statusController, _readingsController, _snapshotController, _rawController]) {
      unawaited(controller.close());
    }
  }

  Future<void> _run() async {
    var attempt = 0;
    while (_running) {
      _setStatus(ConnectionPhase.connecting, message: 'Conectando…');
      final session = ElmSession(_factory!(), log: _log);
      _session = session;
      try {
        await session.open().timeout(const Duration(seconds: 20));
      } catch (e) {
        await session.close();
        if (!_running) break;
        _setStatus(ConnectionPhase.disconnected, message: 'Falha ao conectar: ${_describe(e)}');
        await _wake.wait(_backoffSeconds[math.min(attempt++, _backoffSeconds.length - 1)] * 1000);
        continue;
      }
      attempt = 0;
      try {
        while (_running && !session.isClosed) {
          _setStatus(ConnectionPhase.initializing, message: 'Inicializando adaptador…');
          final info = await _initialize(session);
          if (info == null) {
            _setStatus(ConnectionPhase.noEcu, message: 'A ECU não respondeu — a ignição está ligada?');
            await _wake.wait(5000);
            continue;
          }
          _info = info;
          scheduler.applySupport(info);
          await _poll(session);
          break;
        }
      } catch (e) {
        _log('! ${_describe(e)}');
      }
      await session.close();
      _info = null;
      if (_running) {
        _setStatus(ConnectionPhase.disconnected, message: 'Conexão perdida — reconectando…');
        await _wake.wait(_backoffSeconds[math.min(attempt++, _backoffSeconds.length - 1)] * 1000);
      }
    }
  }

  /// Nulo quando o adaptador responde mas a ECU não (ignição desligada).
  Future<ElmInfo?> _initialize(ElmSession s) async {
    var reset = await s.send('ATZ', timeout: const Duration(seconds: 4));
    if (reset.error == ElmError.timeout) {
      reset = await s.send('ATZ', timeout: const Duration(seconds: 4));
      if (reset.error == ElmError.timeout) throw TimeoutException('O adaptador não respondeu ao ATZ');
    }
    final version = reset.lines.firstWhere((l) => l.toUpperCase().contains('ELM'), orElse: () => 'ELM327 (versão desconhecida)');
    for (final command in ['ATE0', 'ATL0', 'ATS0', 'ATH0', 'ATSP0']) {
      await s.send(command);
    }

    // O primeiro pedido negocia o protocolo; pode demorar.
    final probe = await s.send('0100', timeout: const Duration(seconds: 12));
    final mask = parseMode01(probe, const {0x00: 4})[0x00];
    if (!probe.ok || mask == null) return null;
    final supported = parseSupportedMask(mask, 0x00);
    for (final base in const [0x20, 0x40]) {
      if (!supported.contains(base)) break;
      final next = parseMode01(await s.send('01${hex2(base)}', timeout: const Duration(seconds: 3)), {base: 4})[base];
      if (next == null) break;
      supported.addAll(parseSupportedMask(next, base));
    }

    final protocol = (await s.send('ATDP')).text;
    await s.send('ATAT1');
    final battery = parseVoltage(await s.send('ATRV')) != null;

    var multiPid = false;
    if (protocol.toUpperCase().contains('CAN') && supported.containsAll(const [0x0C, 0x0D])) {
      final test = await s.send('010C0D', timeout: const Duration(seconds: 2));
      multiPid = parseMode01(test, const {0x0C: 2, 0x0D: 1}).length == 2;
    }
    var countHint = false;
    if (supported.contains(0x0C)) {
      countHint = parseMode01(await s.send('010C1'), const {0x0C: 2}).containsKey(0x0C);
    }

    return ElmInfo(
      adapter: s.description,
      version: version,
      protocol: protocol.isEmpty ? 'desconhecido' : protocol,
      supportedPids: supported,
      multiPid: multiPid,
      countHint: countHint,
      batteryAvailable: battery,
    );
  }

  Future<void> _poll(ElmSession s) async {
    final info = _info!;
    var timeouts = 0;
    while (_running && !s.isClosed) {
      final dtc = _dtcRequest;
      if (dtc != null) {
        _dtcRequest = null;
        _setStatus(ConnectionPhase.diagnostics, message: 'Lendo códigos de falha…');
        try {
          dtc.complete(await _readDtcs(s));
        } catch (e) {
          dtc.completeError(e);
        }
        continue;
      }

      final profile = effectiveProfile;
      scheduler.setProfile(profile, nowMs);
      final phase = profile == ReadProfile.idle ? ConnectionPhase.ready : ConnectionPhase.reading;
      if (_status.phase != phase) _setStatus(phase);
      if (profile == ReadProfile.idle) {
        await _wake.wait(300);
        continue;
      }

      final decision = scheduler.next(nowMs, maxBatch: info.multiPid ? 6 : 1);
      if (decision.batch.isEmpty) {
        await _wake.wait(math.min(decision.waitMs, 250));
        continue;
      }

      final batch = decision.batch;
      final started = nowMs;
      ElmResponse response;
      if (!batch.first.isObd) {
        response = await s.send(batch.first.command!, timeout: const Duration(milliseconds: 1500));
        _complete(batch.first, parseVoltage(response), noData: false);
      } else {
        final suffix = batch.length == 1 && info.countHint ? '1' : '';
        final command = '01${batch.map((d) => hex2(d.pid!)).join()}$suffix';
        response = await s.send(command, timeout: const Duration(milliseconds: 1500));
        final parsed = response.ok ? parseMode01(response, {for (final d in batch) d.pid!: d.bytes}) : const <int, List<int>>{};
        for (final def in batch) {
          final bytes = parsed[def.pid];
          _complete(def, bytes == null ? null : def.decode!(bytes), noData: response.error == ElmError.noData);
        }
      }
      scheduler.onRequestDone(nowMs - started, batch.length);

      switch (response.error) {
        case ElmError.timeout:
          if (++timeouts >= 3) throw TimeoutException('O adaptador parou de responder');
        case ElmError.unableToConnect:
          throw StateError('A ECU parou de responder');
        case ElmError.stopped || ElmError.canError || ElmError.busBusy || ElmError.bufferFull:
          timeouts = 0;
          await _wake.wait(100);
        default:
          timeouts = 0;
      }
    }
  }

  Future<DtcReport> _readDtcs(ElmSession s) async {
    final status = parseMode01(await s.send('0101', timeout: const Duration(seconds: 3)), const {0x01: 4})[0x01];
    final codes = <Dtc>[];
    void add(List<String> found, DtcStatus kind) {
      for (final code in found) {
        if (!codes.any((c) => c.code == code)) codes.add(Dtc(code, kind));
      }
    }

    add(parseDtcCodes(await s.send('03', timeout: const Duration(seconds: 5)), 0x43), DtcStatus.confirmed);
    add(parseDtcCodes(await s.send('07', timeout: const Duration(seconds: 5)), 0x47), DtcStatus.pending);
    add(parseDtcCodes(await s.send('0A', timeout: const Duration(seconds: 5)), 0x4A), DtcStatus.permanent);
    return DtcReport(
      at: DateTime.now(),
      milOn: status == null ? null : status[0] & 0x80 != 0,
      storedCount: status == null ? null : status[0] & 0x7F,
      codes: codes,
    );
  }

  void _complete(PidDef def, double? value, {required bool noData}) {
    final now = nowMs;
    scheduler.onResult(def, now, value: value, noData: noData);
    if (value != null && !_readingsController.isClosed) _readingsController.add(Reading(def, value, now));
    _emitSnapshot();
  }

  void _setStatus(ConnectionPhase phase, {String? message}) {
    _status = ConnectionStatus(phase, message: message, info: phase.isConnected ? _info : null);
    if (!_statusController.isClosed) _statusController.add(_status);
    _emitSnapshot();
  }

  void _emitSnapshot() {
    _snapshot = _buildSnapshot();
    if (!_snapshotController.isClosed) _snapshotController.add(_snapshot);
  }

  VehicleSnapshot _buildSnapshot() {
    final now = nowMs;
    return VehicleSnapshot(
      tMs: now,
      status: _status,
      sensors: scheduler.statuses(now),
      totalHz: _status.phase.isConnected ? scheduler.totalHz(now) : 0,
    );
  }

  void _log(String line) {
    _rawLog.add(line);
    while (_rawLog.length > rawLogLimit) {
      _rawLog.removeFirst();
    }
    if (!_rawController.isClosed) _rawController.add(line);
  }

  void _failDtcRequest(Object error) {
    final request = _dtcRequest;
    _dtcRequest = null;
    if (request != null && !request.isCompleted) request.completeError(error);
  }

  static String _describe(Object error) => switch (error) {
        TimeoutException(:final message) => message ?? 'tempo esgotado',
        StateError(:final message) => message,
        _ => error.toString(),
      };
}

/// Espera que pode ser interrompida (troca de perfil, pedido de falhas, parar).
class _Wake {
  Completer<void>? _completer;

  Future<void> wait(int ms) {
    final completer = _completer = Completer<void>();
    final timer = Timer(Duration(milliseconds: ms), () {
      if (!completer.isCompleted) completer.complete();
    });
    return completer.future.whenComplete(timer.cancel);
  }

  void signal() {
    final completer = _completer;
    if (completer != null && !completer.isCompleted) completer.complete();
  }
}
