// UC-202 · CAMBIAR EL MODO DE REGISTRO DE LAS CAMINATAS (archivo nuevo)
//
// Perfil > Ejercicios: la persona elige entre registrar sus caminatas a mano o
// de forma automática. Este caso de uso coordina lo que eso implica:
//  • manual: guarda la preferencia y apaga la detección de movimiento;
//  • automático: pide los permisos, guarda la preferencia y enciende la
//    detección (en Android arranca el servicio en segundo plano).
//
// Los permisos se piden ANTES de guardar nada: si faltan, el modo no cambia. Si
// la detección no se pudo encender, se restaura la preferencia anterior: así lo
// guardado y lo que de verdad ocurre no se contradicen.

import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_preferences_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/auto_recording_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';

/// Resultado de pedir un cambio de modo.
sealed class WalkRecordingChange {
  const WalkRecordingChange();
}

final class WalkRecordingChanged extends WalkRecordingChange {
  const WalkRecordingChanged(this.mode);

  final WalkRecordingMode mode;
}

/// Faltan permisos: el modo no cambió.
final class WalkRecordingPermissionsMissing extends WalkRecordingChange {
  const WalkRecordingPermissionsMissing(this.permission);

  final AutoRecordingPermissionResult permission;
}

/// No se pudo encender la detección: el modo no cambió.
final class WalkRecordingFailed extends WalkRecordingChange {
  const WalkRecordingFailed(this.message);

  final String message;
}

class WalkRecordingModeUseCase {
  WalkRecordingModeUseCase({
    required this._preferences,
    required this._permissions,
    required this._recorder,
  });

  final IExercisePreferencesRepo _preferences;
  final IAutoRecordingPermissionService _permissions;
  final IAutoRecordable _recorder;

  Future<WalkRecordingMode> current() => _preferences.loadWalkRecordingMode();

  Future<WalkRecordingChange> change(WalkRecordingMode mode) async {
    return mode.isAutomatic ? _enableAutomatic() : _disableAutomatic();
  }

  /// Abre los ajustes del sistema para corregir un permiso que faltó.
  Future<bool> openSettingsFor(AutoRecordingPermissionResult permission) =>
      _permissions.openSettingsFor(permission);

  Future<WalkRecordingChange> _disableAutomatic() async {
    await _preferences.saveWalkRecordingMode(WalkRecordingMode.manual);
    // Si el servicio no responde no hay nada más que hacer: lo guardado ya es
    // manual y el servicio lo lee la próxima vez que arranque.
    await _recorder.setAutomaticRecording(false);
    return const WalkRecordingChanged(WalkRecordingMode.manual);
  }

  Future<WalkRecordingChange> _enableAutomatic() async {
    final permission = await _permissions.requestForAutomatic();
    if (!permission.isGranted) {
      return WalkRecordingPermissionsMissing(permission);
    }

    final previous = await _preferences.loadWalkRecordingMode();
    // Primero se guarda: el servicio de Android lee la preferencia al arrancar.
    await _preferences.saveWalkRecordingMode(WalkRecordingMode.automatic);

    final applied = await _recorder.setAutomaticRecording(true);
    if (!applied) {
      await _preferences.saveWalkRecordingMode(previous);
      return const WalkRecordingFailed(
        'No se pudo activar el registro automático. Inténtalo de nuevo.',
      );
    }
    return const WalkRecordingChanged(WalkRecordingMode.automatic);
  }
}
