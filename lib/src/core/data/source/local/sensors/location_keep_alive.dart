// UC-202 · ubicación de bajo consumo para mantener viva la app en iOS (archivo nuevo)
//
// En iOS no existe un servicio en segundo plano: la app solo sigue ejecutándose
// con la pantalla apagada si está usando la ubicación en segundo plano. Durante
// una caminata lo hace el propio GPS de la actividad; pero el modo automático
// necesita escuchar el podómetro TODO el día, sin actividad en curso.
//
// Este objeto pide ubicación en el modo de menor consumo (precisión de varios
// kilómetros, que usa antenas y wifi en vez del GPS, y solo avisa cada 500 m)
// únicamente para que iOS mantenga la app activa. No usa los datos. Requiere el
// permiso de ubicación "Siempre" y UIBackgroundModes=location (Info.plist).
//
// Solo actúa en iOS: en Android el servicio en primer plano ya mantiene viva la
// app.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class LocationKeepAlive {
  StreamSubscription<Position>? _subscription;

  bool get isActive => _subscription != null;

  Future<void> start() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    if (_subscription != null) return;

    try {
      _subscription = Geolocator.getPositionStream(locationSettings: settings)
          .listen(
            (_) {}, // los datos no se usan: solo mantiene viva la app
            onError: (Object error) {
              debugPrint('Background keep-alive location error: $error');
            },
          );
    } catch (error) {
      debugPrint('Could not start background keep-alive location: $error');
    }
  }

  Future<void> stop() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
  }

  /// Ajustes de menor consumo posible que aun así mantienen la app activa.
  @visibleForTesting
  static AppleSettings get settings => AppleSettings(
    accuracy: LocationAccuracy.lowest,
    distanceFilter: 500,
    activityType: ActivityType.fitness,
    pauseLocationUpdatesAutomatically: false,
    showBackgroundLocationIndicator: false,
    allowBackgroundLocationUpdates: true,
  );
}
