
import 'package:flutter/cupertino.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/group_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/group_usecases.dart';

// UC-401 (cambios): los grupos se piden a la API (antes dependía del groupID
// guardado en el teléfono, que podía estar desactualizado) y de paso se
// actualiza ese groupID local.
class GetMemberGroupUseCase implements IGetMemberGroupUseCase{
  final ICurrentUserSession currentUserSession;
  final IGroupRepo groupRepo;
  final IMemberLocalRepo memberLocalRepo;

  const GetMemberGroupUseCase(this.currentUserSession, this.groupRepo, this.memberLocalRepo);

  @override
  Future<MyGroups> execute() async{
    final groups = await groupRepo.getMyGroups();

    // Copia local: si falla no impide ver los grupos.
    try {
      final userUUID = await currentUserSession.getCurrentUserUUID();
      if (userUUID != null) {
        await memberLocalRepo.setGroupID(userUUID, groups.group?.groupID);
      }
    } catch (error) {
      debugPrint('No se guardó el grupo en el teléfono: $error');
    }

    return groups;
  }
}
