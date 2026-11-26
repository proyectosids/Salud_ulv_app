// UC-202 · Fase 2: estados del ajuste Perfil > Ejercicios > Registro de caminatas.
//
// Todos llevan el modo vigente. Los estados de aviso (cambió, faltan permisos,
// falló) son transitorios: el bloc los emite y enseguida vuelve a
// [WalkRecordingModeLoaded], igual que ExerciseTrackingBloc con sus errores.

import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';

abstract class WalkRecordingModeState {
  final WalkRecordingMode mode;
  const WalkRecordingModeState({required this.mode});
}

/// Todavía no se leyó el modo guardado.
class WalkRecordingModeInitial extends WalkRecordingModeState {
  const WalkRecordingModeInitial({super.mode = WalkRecordingMode.manual});
}

class WalkRecordingModeLoaded extends WalkRecordingModeState {
  const WalkRecordingModeLoaded({required super.mode});
}

/// Pidiendo permisos y encendiendo / apagando la detección.
class WalkRecordingModeChanging extends WalkRecordingModeState {
  /// Modo que se está intentando poner.
  final WalkRecordingMode target;
  const WalkRecordingModeChanging({required super.mode, required this.target});
}

/// El modo cambió (aviso para confirmarlo en pantalla).
class WalkRecordingModeChanged extends WalkRecordingModeState {
  const WalkRecordingModeChanged({required super.mode});
}

/// Faltan permisos: el modo no cambió.
class WalkRecordingModePermissionsMissing extends WalkRecordingModeState {
  final String message;
  final bool canOpenSettings;
  const WalkRecordingModePermissionsMissing({
    required super.mode,
    required this.message,
    required this.canOpenSettings,
  });
}

/// No se pudo cambiar: el modo sigue igual.
class WalkRecordingModeFailed extends WalkRecordingModeState {
  final String message;
  const WalkRecordingModeFailed({required super.mode, required this.message});
}
