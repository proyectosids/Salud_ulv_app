import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/activity_sync_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/excercise_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';

// UC-402: envía las actividades pendientes, una por una, y los borrados que
// falten. Se ejecuta al abrir la app y a las 12 am; no avisa a la persona.
class SyncActivitiesUseCase implements ISyncActivitiesUseCase {
  const SyncActivitiesUseCase(
    this.localRepos,
    this.pendingDeletions,
    this.extRepo,
    this.currentUserSession,
  );

  final List<IExerciseLocalRepo> localRepos;
  final IPendingDeletionRepo pendingDeletions;
  final IActivityExtRepo extRepo;
  final ICurrentUserSession currentUserSession;

  /// false si algo quedó pendiente por un fallo (para reintentar después).
  @override
  Future<bool> execute() async {
    final userUUID = await _activeUserUUID();
    if (userUUID == null) return true;

    var complete = true;
    for (final repository in localRepos) {
      final pending = await repository.getUnsynced(userUUID) ?? const [];
      // Una actividad en curso todavía no tiene duración: no se envía.
      for (final activity in pending.where(_isFinished)) {
        try {
          await extRepo.send(activity);
          await repository.markAsSynced(activity.activityID!);
        } on ActivityRejectedException catch (error) {
          debugPrint('$error');
          if (error.isAuthentication) return false;
          complete = false;
        } catch (error) {
          // Sin respuesta: no tiene caso seguir; todo queda pendiente.
          debugPrint('No se pudo enviar la actividad: $error');
          return false;
        }
      }
    }

    for (final deletion in await pendingDeletions.getAll(userUUID)) {
      try {
        await extRepo.delete(deletion);
        await pendingDeletions.remove(deletion.activityID);
      } catch (error) {
        debugPrint('No se pudo borrar la actividad en el servidor: $error');
        complete = false;
      }
    }
    return complete;
  }

  bool _isFinished(IPhysicalActivity activity) =>
      activity.activityID != null &&
      activity.registeredAt != null &&
      (activity.duration?.inMilliseconds ?? 0) > 0;

  /// UUID del usuario si hay sesión y el token sigue vigente.
  Future<String?> _activeUserUUID() async {
    try {
      final token = await currentUserSession.tokenStorageRepo.getUserToken();
      if (token == null || currentUserSession.tokenRepo.isExpired(token)) return null;
      return await currentUserSession.getCurrentUserUUID();
    } catch (error) {
      debugPrint('No se pudo leer la sesión: $error');
      return null;
    }
  }
}
