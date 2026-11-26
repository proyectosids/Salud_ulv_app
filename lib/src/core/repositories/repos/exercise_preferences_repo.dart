// UC-202 · PREFERENCIAS DE EJERCICIO (archivo nuevo)
//
// Ajustes de la persona sobre cómo se registran sus ejercicios. Hoy solo el
// modo de las caminatas (manual / automático); aquí irán los demás.

import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';

abstract class IExercisePreferencesRepo {
  /// Modo guardado; manual si nunca se eligió.
  Future<WalkRecordingMode> loadWalkRecordingMode();

  Future<void> saveWalkRecordingMode(WalkRecordingMode mode);
}
