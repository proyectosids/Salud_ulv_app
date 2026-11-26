import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';

/// UC-402: cuerpo que espera la API para una actividad. El usuario no va: la API
/// lo toma de la sesión.
class ActivityRequestDTO {
  const ActivityRequestDTO._(this.type, this.body);

  /// 'walk' | 'running' | 'cycling'
  final String type;
  final Map<String, dynamic> body;

  static String typeOfCategory(int categoryID) => switch (categoryID) {
    ExerciseCategoryIds.walk => 'walk',
    ExerciseCategoryIds.running => 'running',
    ExerciseCategoryIds.cycling => 'cycling',
    _ => throw UnsupportedError('Tipo de actividad desconocido: $categoryID'),
  };

  factory ActivityRequestDTO.fromDomain(IPhysicalActivity activity) {
    final aerobic = activity as IAerobics;
    final common = <String, dynamic>{
      'activityID': aerobic.activityID,
      'registeredAt': toIsoWithOffset(aerobic.registeredAt!),
      'durationMs': aerobic.duration!.inMilliseconds,
      'caloriesBurned': aerobic.caloriesBurned ?? 0,
      'distance': aerobic.distance ?? 0,
      'avgPace': aerobic.avgPace ?? 0,
      'elevationGain': aerobic.elevationGain ?? 0,
      'avgCadence': aerobic.avgCadence ?? 0,
      // 0 significa que el teléfono no midió.
      'heartRate': (aerobic.heartRate ?? 0) > 0 ? aerobic.heartRate : null,
    };
    return switch (aerobic) {
      Walk walk => ActivityRequestDTO._('walk', {
        ...common,
        'steps': walk.steps ?? 0,
        'avgSteps': walk.avgSteps ?? 0,
        'recordingMode': walk.isAutomatic ? 'automatic' : 'manual',
      }),
      Running running => ActivityRequestDTO._('running', {
        ...common,
        'speed': running.speed ?? 0,
        'avgSpeed': running.avgSpeed ?? 0,
      }),
      Cycling cycling => ActivityRequestDTO._('cycling', {
        ...common,
        'speed': cycling.speed ?? 0,
        'avgSpeed': cycling.avgSpeed ?? 0,
        'avgElevationGain': cycling.avgElevation ?? 0,
      }),
      _ => throw UnsupportedError('Tipo de actividad no admitido'),
    };
  }

  /// Hora local con su desfase (2026-11-26T07:30:00.000-06:00): así el servidor
  /// sabe en qué día cayó para la persona.
  static String toIsoWithOffset(DateTime date) {
    final local = date.toLocal();
    final offset = local.timeZoneOffset;
    String two(int value) => value.abs().toString().padLeft(2, '0');
    final sign = offset.isNegative ? '-' : '+';
    final iso = local.toIso8601String();
    // Sin microsegundos: la API guarda milisegundos.
    final base = iso.length > 23 ? iso.substring(0, 23) : iso;
    return '$base$sign${two(offset.inHours)}:${two(offset.inMinutes.remainder(60))}';
  }
}
