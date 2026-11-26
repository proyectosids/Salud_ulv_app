

import 'package:flutter/cupertino.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/group_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/group_usecases.dart';

// UC-401 (cambios): la regla "una sola vez" la aplica la API (antes se salía en
// silencio según el dato local y la pantalla creía que se había unido).
class JoinGroupUseCase implements IJoinGroupUseCase{
  final IGroupRepo groupRepo;
  final IMemberLocalRepo memberLocalRepo;
  final ICurrentUserSession currentUserSession;

  const JoinGroupUseCase(this.groupRepo, this.memberLocalRepo, this.currentUserSession);

  @override
  Future<void> execute(int groupID) async {
    final userUUID = await currentUserSession.getCurrentUserUUID();
    if(userUUID == null) {
      throw const GroupRequestException(
        'La sesión no está disponible. Inicia sesión nuevamente.',
      );
    }

    await groupRepo.joinGroup(userUUID, groupID);

    // Ya se unió en el servidor: un fallo al copiarlo no es un error.
    try {
      await memberLocalRepo.setGroupID(userUUID, groupID);
    } catch (error) {
      debugPrint('No se guardó el grupo en el teléfono: $error');
    }
  }
}
