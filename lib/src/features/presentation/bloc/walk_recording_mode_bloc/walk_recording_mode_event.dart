// UC-202 · Fase 2: eventos del ajuste Perfil > Ejercicios > Registro de caminatas.

import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';

abstract class WalkRecordingModeEvent {}

/// Lee el modo guardado (al abrir el Perfil).
class LoadWalkRecordingModeEvent extends WalkRecordingModeEvent {}

/// La persona eligió un modo.
///
/// [silent]: el cambio no lo pidió la persona en esta pantalla (p. ej. se apaga
/// el registro automático al cerrar sesión): se aplica igual, pero sin avisos.
class ChangeWalkRecordingModeEvent extends WalkRecordingModeEvent {
  final WalkRecordingMode mode;
  final bool silent;
  ChangeWalkRecordingModeEvent(this.mode, {this.silent = false});
}

/// Abre los ajustes del sistema para conceder el permiso que faltó.
class OpenWalkRecordingSettingsEvent extends WalkRecordingModeEvent {}
