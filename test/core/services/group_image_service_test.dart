import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salud_ulv_app/src/core/data/DTOs/group_dto.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';
import 'package:salud_ulv_app/src/features/services/group_image_service.dart';

// UC-403: la imagen del grupo se descarga una vez por versión. UC-402: la app
// lee el año y la imagen que manda la API.

class _Token implements ITokenStorageRepo {
  @override
  Future<String?> getUserToken() async => 'token-de-prueba';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _first = GroupImageRef(kind: GroupImageKind.ulv, id: 4, version: 'aaaaaaaaaaaaaaaa');
const _second = GroupImageRef(kind: GroupImageKind.ulv, id: 4, version: 'bbbbbbbbbbbbbbbb');

void main() {
  late Directory directory;
  final requests = <http.Request>[];
  var status = 200;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('group_images');
    requests.clear();
    status = 200;
  });
  tearDown(() => directory.delete(recursive: true));

  GroupImageService service() => GroupImageService(
    client: MockClient((request) async {
      requests.add(request);
      return http.Response.bytes([requests.length, 2, 3], status);
    }),
    tokenStorage: _Token(),
    apiUri: (path) => Uri.parse('http://api.test$path'),
    directory: () async => directory,
  );

  List<String> files() => [
    for (final entry in directory.listSync(recursive: true))
      if (entry is File) entry.uri.pathSegments.last,
  ];

  test('descarga con la sesión, guarda y no vuelve a descargar la misma versión', () async {
    expect(await service().load(_first), [1, 2, 3]);
    expect(await service().load(_first), [1, 2, 3]);

    expect(requests.single.url.path, '/groups/images/ulv/4');
    expect(requests.single.headers['Authorization'], 'Bearer token-de-prueba');
    expect(files(), ['ulv_4_aaaaaaaaaaaaaaaa.jpg']);
  });

  test('una versión nueva reemplaza a la anterior', () async {
    await service().load(_first);
    expect(await service().load(_second), [2, 2, 3]);
    expect(files(), ['ulv_4_bbbbbbbbbbbbbbbb.jpg']);
  });

  test('si no se puede descargar devuelve null y no guarda nada', () async {
    status = 404;
    expect(await service().load(_first), isNull);
    expect(files(), isEmpty);
  });

  test('lee el año, el total por mes y la imagen; descarta una versión rara', () {
    final mine = MyGroupsDTO.fromJson({
      'group': {
        'groupID': 4,
        'name': 'Escuela',
        'week': {'start': '2026-11-23', 'end': '2026-11-29'},
        'month': {'start': '2026-11-01', 'end': '2026-11-30'},
        'year': {'start': '2026-01-01', 'end': '2026-12-31'},
        'types': ['walk'],
        'monthlySeries': {'walk': [{'date': '2026-03-01', 'steps': 5, 'distance': 9}]},
        'effort': {'walk': {'year': {'group': {'durationMs': 1000, 'calories': 2}}}},
        'image': {'id': 1, 'version': '0123456789abcdef'},
        'members': [
          {'firstname': 'Ana', 'totals': {'walk': {'year': {'steps': 5, 'distance': 9}}}},
        ],
      },
      'activityGroup': {
        'activityGroupID': 2,
        'name': 'Running',
        'activityType': 'running',
        'image': {'id': 2, 'version': '../../otro'},
        'members': [],
      },
    });

    final group = mine.group!;
    expect(group.image, const GroupImageRef(kind: GroupImageKind.ulv, id: 1, version: '0123456789abcdef'));
    expect(group.progress!.year!.end, DateTime(2026, 12, 31));
    expect(group.progress!.monthlySeries[ActivityGroupType.walk]!.single.steps, 5);
    expect(group.progress!.effort[ActivityGroupType.walk]!.year.group.calories, 2);
    expect(group.members!.single.totals[ActivityGroupType.walk]!.year!.steps, 5);
    expect(mine.activityGroup!.image, isNull);
  });
}
