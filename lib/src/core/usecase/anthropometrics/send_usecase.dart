
import 'package:flutter/cupertino.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_notice_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/check_connection_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/anthropometric_usecase.dart';

// CAMBIOS (envío de antropométricos):
//  • Solo se envían los registros con datos avanzados. Los que solo tienen los
//    básicos quedan pendientes hasta que se les agreguen.
//  • Si algo se envió, se deja pendiente el aviso para la persona (el envío
//    puede ocurrir con la app cerrada).
//  • execute() devuelve false solo si algo quedó pendiente por un fallo.
class SendAnthroUsecase implements ISendAnthroUseCase {
  final IAnthropometricLocalRepo anthropometricLocalRepo;
  final IAnthropometricExtRepo anthropometricExtRepo;
  final ICurrentUserSession currentUserSession;
  final ICheckConnectionRepo checkConnectionRepo;
  final IAnthroSharedNoticeRepo sharedNoticeRepo;

  const SendAnthroUsecase(
    this.anthropometricLocalRepo,
    this.anthropometricExtRepo,
    this.currentUserSession,
    this.checkConnectionRepo,
    this.sharedNoticeRepo,
    );

  @override
  Future<bool> execute() async {
    final userUUID = await currentUserSession.getCurrentUserUUID();
    if(userUUID == null) return true;

    final unsynced = await anthropometricLocalRepo.getUnsynced(userUUID);
    final pending = [
      for (final item in unsynced ?? const [])
        if (item.hasAdvancedData) item,
    ];
    if(pending.isEmpty) return true;

    final hasConnection = await checkConnectionRepo.hasConnection();
    if(!hasConnection) return false;

    // Sending each unsynced data to the APIes
    debugPrint("Pending lenght: ${pending.length}");


    bool complete = true;

    for (final item in pending) {
      try {
        await anthropometricExtRepo.send(item);

        await anthropometricLocalRepo.markAsSynced(
          item.anthropometricID!,
        );

        await sharedNoticeRepo.markPending(userUUID);
      } catch (e) {
        debugPrint("Item not sent to API");
        complete = false;
      }
    }

    return complete;
  }
}
