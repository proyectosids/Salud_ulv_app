import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/data/source/local/preferences/anthro_notice_store.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_notice_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/check_connection_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/send_usecase.dart';
import 'package:salud_ulv_app/src/features/services/anthro_sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Envío de antropométricos: solo registros con datos avanzados y aviso
// pendiente cuando algo se envía.

class _Local implements IAnthropometricLocalRepo {
  _Local(this.records);

  final List<Anthropometrics> records;
  final synced = <String>{};

  @override
  Future<List<Anthropometrics>?> getUnsynced(String userUUID) async => [
    for (final record in records)
      if (!synced.contains(record.anthropometricID)) record,
  ];

  @override
  Future<void> markAsSynced(String anthropometricID) async =>
      synced.add(anthropometricID);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Api implements IAnthropometricExtRepo {
  final sent = <String>[];
  final failing = <String>{};

  @override
  Future<void> send(Anthropometrics data) async {
    if (failing.contains(data.anthropometricID)) throw Exception('500');
    sent.add(data.anthropometricID!);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Session implements ICurrentUserSession {
  _Session([this.userUUID = 'USUARIO']);

  final String? userUUID;

  @override
  Future<String?> getCurrentUserUUID() async => userUUID;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Connection implements ICheckConnectionRepo {
  _Connection([this.online = true]);

  final bool online;

  @override
  Future<bool> hasConnection() async => online;
}

class _Notice implements IAnthroSharedNoticeRepo {
  final pending = <String>{};

  @override
  Future<void> markPending(String userUUID) async => pending.add(userUUID);

  @override
  Future<bool> take(String userUUID) async => pending.remove(userUUID);
}

Anthropometrics _record(
  String id, {
  double smm = 30,
  double fatMass = 12,
  double bodyFat = 20,
  double whr = 0.9,
}) => Anthropometrics(
  anthropometricID: id,
  height: 170,
  weight: 70,
  bmi: 24,
  smm: smm,
  fatMass: fatMass,
  bodyFatPercentage: bodyFat,
  whr: whr,
  registeredAt: DateTime(2026, 11, 26),
);

Anthropometrics _basicOnly(String id) =>
    _record(id, smm: 0, fatMass: 0, bodyFat: 0, whr: 0);

void main() {
  late _Api api;
  late _Notice notice;

  setUp(() {
    api = _Api();
    notice = _Notice();
  });

  SendAnthroUsecase useCase(
    _Local local, {
    bool online = true,
    String? userUUID = 'USUARIO',
  }) => SendAnthroUsecase(
    local,
    api,
    _Session(userUUID),
    _Connection(online),
    notice,
  );

  test('solo envía los registros que ya tienen datos avanzados', () async {
    final local = _Local([_basicOnly('BASICO'), _record('COMPLETO')]);

    expect(await useCase(local).execute(), isTrue);
    expect(api.sent, ['COMPLETO']);
    expect(local.synced, {'COMPLETO'});
    expect(notice.pending, {'USUARIO'});
  });

  test('una masa de grasa de 0 es un dato avanzado válido', () async {
    final local = _Local([_record('SIN_GRASA', fatMass: 0)]);

    await useCase(local).execute();

    expect(api.sent, ['SIN_GRASA']);
  });

  test('con solo datos básicos no envía ni avisa', () async {
    final local = _Local([_basicOnly('BASICO')]);

    expect(await useCase(local).execute(), isTrue);
    expect(api.sent, isEmpty);
    expect(local.synced, isEmpty);
    expect(notice.pending, isEmpty);
  });

  test('sin conexión queda pendiente y no avisa', () async {
    final local = _Local([_record('COMPLETO')]);

    expect(await useCase(local, online: false).execute(), isFalse);
    expect(local.synced, isEmpty);
    expect(notice.pending, isEmpty);
  });

  test('si uno falla, los demás se envían y pide reintentar', () async {
    api.failing.add('FALLA');
    final local = _Local([_record('FALLA'), _record('BIEN')]);

    expect(await useCase(local).execute(), isFalse);
    expect(local.synced, {'BIEN'});
    expect(notice.pending, {'USUARIO'});
  });

  test('sin sesión no envía nada', () async {
    final local = _Local([_record('COMPLETO')]);

    await useCase(local, userUUID: null).execute();

    expect(api.sent, isEmpty);
  });

  test('el aviso guardado se muestra una sola vez y es por persona', () async {
    SharedPreferences.setMockInitialValues({});
    const store = AnthroSharedNoticeStore();

    await store.markPending('ANA');

    expect(await store.take('LUIS'), isFalse);
    expect(await store.take('ANA'), isTrue);
    expect(await store.take('ANA'), isFalse);
  });

  group('CoalescingTask', () {
    test('lo pedido mientras corre se repite al terminar', () async {
      var runs = 0;
      final gate = Completer<void>();
      final task = CoalescingTask(() async {
        runs++;
        if (runs == 1) await gate.future;
        return true;
      });

      final first = task.run();
      final second = task.run();
      final third = task.run();
      gate.complete();
      await Future.wait([first, second, third]);

      expect(runs, 2);
    });

    test('un fallo devuelve false y permite volver a intentar', () async {
      var runs = 0;
      final task = CoalescingTask(() async {
        if (++runs == 1) throw Exception('sin red');
        return true;
      });

      expect(await task.run(), isFalse);
      expect(await task.run(), isTrue);
    });
  });
}
