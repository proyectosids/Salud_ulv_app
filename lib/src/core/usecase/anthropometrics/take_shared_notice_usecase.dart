// Consulta el aviso pendiente de datos antropométricos compartidos de la
// persona en sesión (archivo nuevo).

import 'package:salud_ulv_app/src/core/repositories/repos/anthro_notice_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/anthropometric_usecase.dart';

class TakeAnthroSharedNoticeUsecase implements ITakeAnthroSharedNoticeUseCase {
  const TakeAnthroSharedNoticeUsecase(this.noticeRepo, this.currentUserSession);

  final IAnthroSharedNoticeRepo noticeRepo;
  final ICurrentUserSession currentUserSession;

  @override
  Future<bool> execute() async {
    final userUUID = await currentUserSession.getCurrentUserUUID();
    if (userUUID == null) return false;
    return noticeRepo.take(userUUID);
  }
}
