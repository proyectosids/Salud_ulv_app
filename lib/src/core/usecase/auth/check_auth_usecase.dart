import 'dart:async';

import 'package:salud_ulv_app/src/core/models/roles.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/auth_usecase.dart';

class CheckAuthUsecase implements ICheckAuthUseCase {
  final ITokenStorageRepo tokenStorageRepo;
  final ITokenRepo tokenRepo;
  final ICurrentUserSession currentUserService;
  final IUserLocalRepo userLocalRepo;

  // Renovación de sesión (parámetro agregado): opcional para no romper a quien
  // ya construye este caso de uso sin él.
  final IRefreshSessionUseCase? refreshSession;

  const CheckAuthUsecase(
    this.tokenStorageRepo,
    this.tokenRepo,
    this.currentUserService,
    this.userLocalRepo, {
    this.refreshSession,
  });

  @override
  Future<UserRole?> execute() async {
    final token = await tokenStorageRepo.getUserToken();
    if (token == null) return null;

    final isExpired = tokenRepo.isExpired(token);
    if (isExpired) {
      await tokenStorageRepo.deleteToken();
      return null;
    }

    // Renovación de sesión: el usuario abrió la app con un token vigente, se
    // pide uno nuevo (21 días más). En segundo plano para no retrasar la
    // pantalla de inicio; si falla, no pasa nada.
    final renewal = refreshSession;
    if (renewal != null) unawaited(renewal.execute());

    // Checks current tole and return the proper user type
    final userUUID = await currentUserService.getCurrentUserUUID();
    if (userUUID == null) return null;

    final role = await userLocalRepo.getCurrentRole(userUUID);
    final currentRole = role.toUserRole();

    // final userType = switch (currentRole) {
    //   "Member" => Member,
    //   "Admin" => Admin,
    //   _ => null
    // };

    return currentRole;
  }
}
