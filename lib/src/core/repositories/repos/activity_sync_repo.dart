import 'package:salud_ulv_app/src/core/models/exercises.dart';

// UC-402: envío de cada actividad a la API.

/// Actividad borrada en el teléfono que falta borrar en el servidor.
class PendingActivityDeletion {
  const PendingActivityDeletion({required this.activityID, required this.categoryID});

  final String activityID;
  final int categoryID;
}

abstract class IPendingDeletionRepo {
  Future<List<PendingActivityDeletion>> getAll(String userUUID);
  Future<void> remove(String activityID);
}

/// La API respondió y no aceptó la petición.
class ActivityRejectedException implements Exception {
  const ActivityRejectedException(this.statusCode);

  final int statusCode;

  bool get isAuthentication => statusCode == 401;

  @override
  String toString() => 'La API rechazó la actividad (HTTP $statusCode)';
}

abstract class IActivityExtRepo {
  Future<void> send(IPhysicalActivity activity);
  Future<void> delete(PendingActivityDeletion deletion);
}
