// UC-202 · ALMACÉN DE PREFERENCIAS DE EJERCICIO (archivo nuevo)
//
// Guarda el modo de registro de las caminatas en SharedPreferences (igual que
// StepCalibrationStore y el tema de la app). Lo lee tanto la app como el
// servicio en segundo plano de Android, que es otro isolate: por eso cada
// lectura hace reload(), porque SharedPreferences guarda una copia en memoria
// por isolate y, sin recargarla, el servicio vería un valor viejo.

import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_preferences_repo.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ExercisePreferencesStore implements IExercisePreferencesRepo {
  const ExercisePreferencesStore();

  static const walkRecordingModeKey = 'walk_recording_mode';

  @override
  Future<WalkRecordingMode> loadWalkRecordingMode() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.reload();
    return WalkRecordingMode.fromName(
      preferences.getString(walkRecordingModeKey),
    );
  }

  @override
  Future<void> saveWalkRecordingMode(WalkRecordingMode mode) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(walkRecordingModeKey, mode.name);
  }
}
