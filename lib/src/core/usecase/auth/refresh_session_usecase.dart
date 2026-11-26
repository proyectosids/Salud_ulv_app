// RENOVACIÓN DE SESIÓN (archivo nuevo)
//
// El token de sesión dura 21 días y la app lo renueva cada vez que el usuario la
// abre, así que en la práctica la sesión se cierra tras 3 semanas SIN abrir la
// app. Un token no se puede alargar en el teléfono (está firmado por la API),
// por eso se le pide a la API uno nuevo con el vigente.
//
// Es un intento "de mejor esfuerzo": sin internet, con un token ya vencido o si
// la API no lo renueva, no pasa nada (se conserva el token actual) y nunca se
// cierra la sesión por esto.

import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/auth_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/auth_usecase.dart';

class RefreshSessionUseCase implements IRefreshSessionUseCase {
  final ITokenStorageRepo tokenStorageRepo;
  final ITokenRepo tokenRepo;
  final IAuthExtRepo authRepo;

  const RefreshSessionUseCase(
    this.tokenStorageRepo,
    this.tokenRepo,
    this.authRepo,
  );

  @override
  Future<bool> execute() async {
    try {
      final token = await tokenStorageRepo.getUserToken();
      if (token == null || tokenRepo.isExpired(token)) return false;

      final renewed = await authRepo.refreshSession(token);
      await tokenStorageRepo.saveUserToken(renewed);
      return true;
    } catch (error) {
      debugPrint('No se renovó la sesión: $error');
      return false;
    }
  }
}
