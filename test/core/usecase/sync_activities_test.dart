import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salud_ulv_app/src/core/data/source/network/exercise_controller.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/activity_sync_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/excercise_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/sync_activities.dart';

import '../../helpers/session_fakes.dart';

// UC-402: envío actividad por actividad.

class _Local implements IExerciseLocalRepo {
  _Local(this.items);

  final List<IPhysicalActivity> items;
  final synced = <String>[];

  @override
  Future<List<IPhysicalActivity>?> getUnsynced(String userUUID) async =>
      items.where((a) => !synced.contains(a.activityID)).toList();

  @override
  Future<void> markAsSynced(String activityID) async => synced.add(activityID);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Deletions implements IPendingDeletionRepo {
  final pending = <PendingActivityDeletion>[];

  @override
  Future<List<PendingActivityDeletion>> getAll(String userUUID) async => [...pending];

  @override
  Future<void> remove(String activityID) async =>
      pending.removeWhere((item) => item.activityID == activityID);
}

Walk _walk(String id, {int minutes = 30}) => Walk(
  activityID: id,
  userUUID: testUserUUID,
  category: 1,
  duration: Duration(minutes: minutes),
  caloriesBurned: 100,
  registeredAt: DateTime(2026, 11, 26, 7, 30),
  distance: 2000,
  avgPace: 15,
  elevationGain: 1,
  avgCadence: 100,
  steps: 2600,
  avgSteps: 2600,
);

void main() {
  late _Deletions deletions;
  final requests = <http.Request>[];
  var status = 200;

  SyncActivitiesUseCase useCase(_Local local, [String? token = 'token']) {
    final storage = MemoryTokenStorage(token);
    return SyncActivitiesUseCase(
      [local],
      deletions,
      ExerciseController(
        client: MockClient((request) async {
          requests.add(request);
          return http.Response('{}', status);
        }),
        tokenStorage: storage,
        apiUri: (path) => Uri.parse('http://api.test$path'),
      ),
      FakeUserSession(storage),
    );
  }

  setUp(() {
    deletions = _Deletions();
    requests.clear();
    status = 200;
  });

  test('envía las terminadas con su hora y desfase; la que está en curso espera', () async {
    final local = _Local([_walk('a'), _walk('en-curso', minutes: 0)]);

    expect(await useCase(local).execute(), isTrue);

    expect(requests.single.url.path, '/exercise/walk');
    final body = jsonDecode(requests.single.body) as Map<String, dynamic>;
    expect(body['registeredAt'], matches(r'^2026-11-26T07:30:00\.000[+-]\d\d:\d\d$'));
    expect(body['steps'], 2600);
    expect(body.containsKey('userUUID'), isFalse);
    expect(local.synced, ['a']);
  });

  test('si la API la rechaza queda pendiente', () async {
    status = 422;
    final local = _Local([_walk('a')]);
    expect(await useCase(local).execute(), isFalse);
    expect(local.synced, isEmpty);
  });

  test('borra en el servidor lo borrado en el teléfono', () async {
    deletions.pending.add(const PendingActivityDeletion(activityID: 'x', categoryID: 2));
    expect(await useCase(_Local([])).execute(), isTrue);
    expect(requests.single.method, 'DELETE');
    expect(requests.single.url.path, '/exercise/running/x');
    expect(deletions.pending, isEmpty);
  });

  test('sin sesión o con el token vencido no pide nada', () async {
    for (final token in [null, 'expired']) {
      await useCase(_Local([_walk('a')]), token).execute();
    }
    expect(requests, isEmpty);
  });
}
