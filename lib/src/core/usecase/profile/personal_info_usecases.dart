import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/models/personal_info.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/personal_info_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/profile_usecase.dart';

// UC-502: consultar y guardar los datos personales.

class LoadPersonalInfoUseCase implements ILoadPersonalInfoUseCase {
  final IPersonalInfoLocalRepo localRepo;
  final IPersonalInfoRemoteRepo remoteRepo;
  final ICurrentUserSession currentUserSession;

  const LoadPersonalInfoUseCase(
    this.localRepo,
    this.remoteRepo,
    this.currentUserSession,
  );

  /// Trae lo guardado en el servidor y lo copia al teléfono. Sin conexión
  /// devuelve lo local. Un dato que solo existe en el teléfono (el sexo elegido
  /// antes de este cambio) se conserva y no se envía hasta que se guarde.
  @override
  Future<PersonalInfo> execute() async {
    final userUUID = await currentUserSession.getCurrentUserUUID();
    if (userUUID == null) return const PersonalInfo();

    final local = await localRepo.getPersonalInfo(userUUID);
    try {
      final remote = await remoteRepo.fetch();
      if (remote.gender == null && remote.dateOfBirth == null) return local;

      final merged = PersonalInfo(
        gender: remote.gender ?? local.gender,
        dateOfBirth: remote.dateOfBirth ?? local.dateOfBirth,
      );
      await localRepo.savePersonalInfo(userUUID, merged);
      return merged;
    } catch (e) {
      debugPrint('Personal info not refreshed: $e');
      return local;
    }
  }
}

class SavePersonalInfoUseCase implements ISavePersonalInfoUseCase {
  final IPersonalInfoLocalRepo localRepo;
  final IPersonalInfoRemoteRepo remoteRepo;
  final ICurrentUserSession currentUserSession;

  const SavePersonalInfoUseCase(
    this.localRepo,
    this.remoteRepo,
    this.currentUserSession,
  );

  /// Primero el servidor: si falla, no se guarda nada en ningún lado.
  @override
  Future<void> execute(PersonalInfo info) async {
    final userUUID = await currentUserSession.getCurrentUserUUID();
    if (userUUID == null) {
      throw const PersonalInfoRequestException(
        'Tu sesión no es válida. Inicia sesión nuevamente.',
      );
    }

    await remoteRepo.save(info);
    await localRepo.savePersonalInfo(userUUID, info);
  }
}
