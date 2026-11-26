

import 'package:salud_ulv_app/src/core/models/group.dart';

// UC-401 (cambios): "mi grupo" devuelve los dos grupos; contratos de los grupos
// de actividad.

abstract class IGetGroupListUseCase{
  Future<List<IGroup>?> execute();
}

abstract class IJoinGroupUseCase {
  Future<void> execute(int groupID);
}

abstract class IGetMemberGroupUseCase {
  Future<MyGroups> execute();
}

abstract class ICheckGroupMembershipUseCase {
  Future<bool> execute();
}

abstract class IGetActivityGroupsUseCase {
  Future<List<ActivityGroup>> execute();
}

abstract class IJoinActivityGroupUseCase {
  Future<void> execute(int activityGroupID);
}

abstract class ILeaveActivityGroupUseCase {
  Future<void> execute();
}
