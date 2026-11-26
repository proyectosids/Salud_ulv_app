
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/group_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/group_usecases.dart';

// UC-401 (cambios): una lista vacía ya no se confunde con un error y lo que
// falta (sesión u ocupación) se explica con un mensaje. Ya no se pregunta antes
// por la conexión: si no hay red, la petición lo dice (connectivity_plus a
// veces informa "sin conexión" con internet funcionando).
class GetGroupsListUseCase implements IGetGroupListUseCase {
  final IGroupRepo groupRepo;
  final ICurrentUserSession currentUserSession;
  final IMemberLocalRepo memberLocalRepo;

  const GetGroupsListUseCase(
    this.groupRepo,
    this.currentUserSession,
    this.memberLocalRepo,
  );

  @override
  Future<List<IGroup>?> execute() async {
    final userUUID = await currentUserSession.getCurrentUserUUID();
    if (userUUID == null) {
      throw const GroupRequestException(
        'La sesión no está disponible. Inicia sesión nuevamente.',
      );
    }

    final userType = await memberLocalRepo.getMemberTypeID(userUUID);
    if (userType != 1 && userType != 2) {
      throw const GroupRequestException(
        'Tu cuenta no tiene ocupación registrada (estudiante o empleado). Contacta a Salud ULV.',
      );
    }

    return await groupRepo.getGroupsList(userType!) ?? [];
  }
}
