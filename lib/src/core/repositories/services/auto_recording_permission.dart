// UC-202 · PERMISOS DEL MODO AUTOMÁTICO (archivo nuevo)
//
// Para registrar caminatas solas con la app cerrada no bastan los permisos de
// una caminata manual (ubicación mientras se usa la app + actividad física):
// además hace falta la ubicación "Siempre". Esta interfaz agrupa todo lo que se
// pide al activar el modo automático en Perfil > Ejercicios.
//
// Reutiliza [IExercisePermissionService] para la parte común y solo añade la
// ubicación "Siempre".

import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';

class AutoRecordingPermissionResult {
  const AutoRecordingPermissionResult._({
    this.basic,
    this.alwaysLocationNeeded = false,
  });

  const AutoRecordingPermissionResult.granted() : this._();

  /// Falta alguno de los permisos que ya pide una caminata manual.
  const AutoRecordingPermissionResult.basicDenied(
    ExercisePermissionResult basic,
  ) : this._(basic: basic);

  /// Los permisos básicos están, pero la ubicación no es "Siempre".
  const AutoRecordingPermissionResult.alwaysLocationNeeded()
    : this._(alwaysLocationNeeded: true);

  /// Detalle cuando falta un permiso básico.
  final ExercisePermissionResult? basic;

  final bool alwaysLocationNeeded;

  bool get isGranted => basic == null && !alwaysLocationNeeded;

  bool get canOpenSettings =>
      alwaysLocationNeeded || (basic?.canOpenSettings ?? false);

  String get message {
    if (alwaysLocationNeeded) {
      return 'Para registrar tus caminatas con la app cerrada, permite la '
          'ubicación «Siempre» (en Android, «Permitir todo el tiempo») en los '
          'ajustes de Salud ULV.';
    }
    return basic?.message ?? '';
  }
}

abstract class IAutoRecordingPermissionService {
  /// Pide, en orden, lo necesario para el modo automático. Muestra los diálogos
  /// del sistema que correspondan; no abre los ajustes por su cuenta.
  Future<AutoRecordingPermissionResult> requestForAutomatic();

  /// Abre los ajustes del sistema donde la persona puede corregir [result].
  Future<bool> openSettingsFor(AutoRecordingPermissionResult result);
}
