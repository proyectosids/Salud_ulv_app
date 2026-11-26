// INVITADO DESACTIVADO · CERRAR SESIONES DE INVITADO (archivo nuevo)
//
// La app ya no admite invitados (regla de negocio). Quien entró como invitado
// antes de actualizar conserva un token vigente en el teléfono, así que se
// cierra su sesión al abrir la app. Igual que al cerrar sesión (UC-202), el
// registro automático de caminatas queda apagado: sin cuenta no hay dónde
// guardarlas. No borra nada de la base de datos local.
//
// Para reactivar el invitado hay que quitar la llamada en main.dart, además de
// descomentar los bloques de splash_page.dart.

import 'package:salud_ulv_app/src/core/models/roles.dart';
import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_preferences_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';

class CloseGuestSessionUseCase {
  const CloseGuestSessionUseCase(
    this.tokenStorageRepo,
    this.tokenRepo,
    this.preferences,
  );

  final ITokenStorageRepo tokenStorageRepo;
  final ITokenRepo tokenRepo;
  final IExercisePreferencesRepo preferences;

  /// Devuelve true si había una sesión de invitado y se cerró.
  Future<bool> execute() async {
    final token = await tokenStorageRepo.getUserToken();
    if (token == null) return false;

    // Solo el token que firmaba la propia app para invitados trae ese rol: la
    // API entrega únicamente Admin y Member.
    final roles = tokenRepo.decode(token)['roles'];
    if (roles is! List || !roles.contains(RoleStrings.guest)) return false;

    await tokenStorageRepo.deleteToken();
    await preferences.saveWalkRecordingMode(WalkRecordingMode.manual);
    return true;
  }
}
