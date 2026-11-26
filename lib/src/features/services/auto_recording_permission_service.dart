// UC-202 · PERMISOS DEL MODO AUTOMÁTICO, IMPLEMENTACIÓN (archivo nuevo)
//
// Pide lo necesario para registrar caminatas solas con la app cerrada:
//  1. Lo mismo que una caminata manual (ubicación, actividad física y
//     notificaciones), con el servicio que ya existe: así se conservan sus
//     reglas de "no insistir" y sus mensajes.
//  2. La ubicación "Siempre", con permission_handler en ambos sistemas:
//      • Android 10: diálogo del sistema con "Permitir todo el tiempo".
//      • Android 11+: el sistema no permite pedirlo en un diálogo; permission_handler
//        lleva a la persona a la pantalla de permisos de la app y espera su regreso.
//      • iOS: sube de "Al usar la app" a "Siempre" con el aviso del sistema (que
//        iOS muestra una sola vez; si la persona ya lo rechazó, hay que ir a
//        Ajustes). permission_handler_apple se integra por Swift Package Manager y
//        activa este permiso al encontrar NSLocationAlwaysAndWhenInUseUsageDescription
//        en Info.plist; el Podfile no interviene. La petición de geolocator_apple
//        no cambia: solo pide "Al usar la app", así las caminatas manuales piden
//        lo mismo que antes.

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:salud_ulv_app/src/core/repositories/services/auto_recording_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';

class AutoRecordingPermissionService
    implements IAutoRecordingPermissionService {
  AutoRecordingPermissionService(this._exercisePermissions);

  final IExercisePermissionService _exercisePermissions;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<AutoRecordingPermissionResult> requestForAutomatic() async {
    final basic = await _exercisePermissions.requestWhenNeeded();
    if (!basic.isGranted) {
      return AutoRecordingPermissionResult.basicDenied(basic);
    }

    if (await _hasAlwaysLocation()) {
      return const AutoRecordingPermissionResult.granted();
    }

    await Permission.locationAlways.request();
    if (await _hasAlwaysLocation()) {
      return const AutoRecordingPermissionResult.granted();
    }

    return const AutoRecordingPermissionResult.alwaysLocationNeeded();
  }

  @override
  Future<bool> openSettingsFor(AutoRecordingPermissionResult result) {
    final basic = result.basic;
    if (basic != null) return _exercisePermissions.openSettingsFor(basic.issue);
    return Geolocator.openAppSettings();
  }

  Future<bool> _hasAlwaysLocation() async {
    if (_isAndroid) {
      // En Android 9 o menos no existe el permiso aparte: con la ubicación
      // concedida ya se puede usar en segundo plano, y permission_handler lo
      // informa así.
      return (await Permission.locationAlways.status).isGranted;
    }
    return await Geolocator.checkPermission() == LocationPermission.always;
  }
}
