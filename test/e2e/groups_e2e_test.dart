// UC-401 · PRUEBA DE PUNTA A PUNTA (la app real contra la API real)
//
// No corre sola: la lanza salud_ulv_api/tests/e2e/groups.e2e.test.ts, que
// levanta la API sobre una base de PRUEBA de SQL Server y pasa estas variables
// de entorno. Sin ellas se omite, así que `flutter test` no necesita API.
//
//   E2E_API_URL      dirección de la API de prueba
//   E2E_TOKEN        sesión de un empleado de prueba sin grupo
//   E2E_GROUP_ID     grupo de ULV (nivel más bajo) al que se une
//   E2E_ACTIVITY_ID  grupo de actividad al que se une y del que sale
//
// Casos de uso y controlador HTTP reales; solo la sesión y la copia local del
// miembro son en memoria (sqflite no está disponible en las pruebas).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/data/source/network/group_controller.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/group_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/group/activity_group_use_cases.dart';
import 'package:salud_ulv_app/src/core/usecase/group/get_groups_list.dart';
import 'package:salud_ulv_app/src/core/usecase/group/get_member_group.dart';
import 'package:salud_ulv_app/src/core/usecase/group/join_group_use_case.dart';

class _Token implements ITokenStorageRepo {
  _Token(this.token);

  final String? token;

  @override
  Future<String?> getUserToken() async => token;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Session implements ICurrentUserSession {
  @override
  Future<String?> getCurrentUserUUID() async => 'e2e';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Members implements IMemberLocalRepo {
  int? groupID;

  @override
  Future<int?> getMemberTypeID(String userUUID) async => 1;

  @override
  Future<void> setGroupID(String userUUID, int? value) async => groupID = value;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final apiUrl = Platform.environment['E2E_API_URL'];
  final token = Platform.environment['E2E_TOKEN'];
  final groupID = int.tryParse(Platform.environment['E2E_GROUP_ID'] ?? '');
  final activityID = int.tryParse(
    Platform.environment['E2E_ACTIVITY_ID'] ?? '',
  );
  final configured =
      apiUrl != null && token != null && groupID != null && activityID != null;

  test(
    'la app lista, se une una sola vez, ve su grupo y entra y sale de actividad',
    () async {
      final groups = GroupController(
        tokenStorage: _Token(token),
        apiUri: (path) => Uri.parse('$apiUrl$path'),
      );
      final session = _Session();
      final members = _Members();
      final myGroups = GetMemberGroupUseCase(session, groups, members);

      // Sin grupo: la app muestra la pantalla vacía.
      expect((await myGroups.execute()).isEmpty, isTrue);

      final tree = await GetGroupsListUseCase(groups, session, members)
          .execute();
      final target = tree!.singleWhere((group) => group.groupID == groupID);
      expect(target.isJoinable, isTrue);
      expect(target.parentGroupID, isNotNull);

      final join = JoinGroupUseCase(groups, members, session);
      await join.execute(groupID!);
      expect(members.groupID, groupID);

      final joined = (await myGroups.execute()).group!;
      expect(joined.groupID, groupID);
      expect(joined.name, target.name);
      expect(joined.path, isNotEmpty);
      expect(joined.members, isNotEmpty);

      await expectLater(
        join.execute(groupID),
        throwsA(
          isA<GroupRequestException>().having(
            (error) => error.code,
            'code',
            GroupRequestException.alreadyInGroup,
          ),
        ),
      );

      final activities = await GetActivityGroupsUseCase(groups).execute();
      expect(
        activities.map((group) => group.activityGroupID),
        contains(activityID),
      );
      await JoinActivityGroupUseCase(groups).execute(activityID!);
      var mine = await myGroups.execute();
      expect(mine.activityGroup!.activityGroupID, activityID);
      expect(mine.activityGroup!.members, isNotEmpty);

      await LeaveActivityGroupUseCase(groups).execute();
      mine = await myGroups.execute();
      expect(mine.activityGroup, isNull);
      expect(mine.group!.groupID, groupID);
    },
    skip: configured ? false : 'Requiere la API de prueba (ver cabecera)',
  );
}
