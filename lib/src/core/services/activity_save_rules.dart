// REGLA DE "ACTIVIDAD MUY CORTA" (archivo nuevo)
//
// Cuándo una actividad merece guardarse. Antes la condición estaba escrita en
// cada rastreador; ahora la usan ellos al guardar y la pantalla de actividades
// al tocar ✓: si no se puede guardar, se descarta sin mostrar el resumen.

import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';

const int minimumActivitySeconds = 10;

/// Caminata: al menos [minimumActivitySeconds] y algún paso. Running y
/// ciclismo: al menos [minimumActivitySeconds] y algo de distancia.
bool isActivitySavable({
  required int categoryID,
  required Duration? elapsed,
  int? steps,
  double? distance,
}) {
  if (elapsed == null || elapsed.inSeconds < minimumActivitySeconds) {
    return false;
  }
  if (categoryID == ExerciseCategoryIds.walk) {
    return steps != null && steps != 0;
  }
  return distance != null && distance != 0;
}
