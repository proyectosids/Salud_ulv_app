// UC-202 · MODELOS DE LA SESIÓN DE CAMINATA (archivo nuevo)
//
// Vocabulario compartido entre el motor de la caminata, su supervisión
// (pausa / detención automáticas) y la interfaz. El motor corre en lugares
// distintos según el sistema: en Android dentro del servicio en segundo plano
// (otro isolate) y en iOS dentro de la propia app. Por eso estos tipos son
// Dart puro y viajan entre isolates como Map de valores simples
// (toMap / fromMap): el canal del servicio solo admite JSON.

import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';

/// Por qué está en pausa la actividad.
///
/// - [user]: la pausó la persona; solo la reanuda ella.
/// - [inactivity]: la pausó la supervisión por falta de movimiento; se
///   reanuda sola cuando vuelve a detectar pasos.
enum WalkPauseReason { none, user, inactivity }

/// Por qué la supervisión detuvo y guardó la actividad por su cuenta.
enum WalkStopReason { inactivity, midnight }

enum WalkSessionPhase { idle, tracking, paused }

/// Aviso que emite la supervisión cuando cambia el estado sin que la persona
/// haya tocado nada. Quien lo recibe (la pantalla, las notificaciones) solo
/// refleja el cambio; la supervisión ya actuó sobre el motor.
sealed class WalkSessionEvent {
  const WalkSessionEvent();
}

/// Iniciada sola al detectar que la persona camina (modo automático).
/// UC-202 · Fase 2.
final class WalkAutoStarted extends WalkSessionEvent {
  const WalkAutoStarted();
}

/// Pausada por falta de movimiento.
final class WalkAutoPaused extends WalkSessionEvent {
  const WalkAutoPaused();
}

/// Retomada sola al detectar movimiento de nuevo.
final class WalkAutoResumed extends WalkSessionEvent {
  const WalkAutoResumed();
}

/// Detenida por la supervisión (inactividad larga o cambio de día).
///
/// [saved] false = no se guardó (era demasiado corta o falló el guardado);
/// [message] explica el motivo en ese caso.
final class WalkAutoStopped extends WalkSessionEvent {
  const WalkAutoStopped({
    required this.reason,
    required this.saved,
    this.message,
    this.distanceMeters,
    this.elapsed,
  });

  final WalkStopReason reason;
  final bool saved;
  final String? message;
  final double? distanceMeters;
  final Duration? elapsed;
}

/// Reduce un recorrido a un máximo de [maxPoints] puntos para enviarlo por el
/// canal del servicio (viaja como JSON: una caminata larga tiene miles de
/// puntos). Conserva siempre el primero y el último y reparte el resto de forma
/// pareja, de modo que la forma de la ruta se mantiene.
List<Coordinates> limitRoutePoints(
  List<Coordinates> points, {
  int maxPoints = 1500,
}) {
  if (maxPoints < 2 || points.length <= maxPoints) return points;

  final step = (points.length - 1) / (maxPoints - 1);
  return [for (var i = 0; i < maxPoints; i++) points[(i * step).round()]];
}

/// Foto del estado de la caminata para enviarla del motor a la interfaz.
class WalkSessionSnapshot {
  const WalkSessionSnapshot({
    this.phase = WalkSessionPhase.idle,
    this.pauseReason = WalkPauseReason.none,
    this.elapsed = Duration.zero,
    this.distanceMeters,
    this.steps,
    this.caloriesBurned,
    this.startLocation,
    this.currentLocation,
    this.route,
  });

  final WalkSessionPhase phase;
  final WalkPauseReason pauseReason;
  final Duration elapsed;
  final double? distanceMeters;
  final int? steps;
  final double? caloriesBurned;
  final Coordinates? startLocation;
  final Coordinates? currentLocation;

  /// Recorrido hasta ahora. Solo se envía al reabrir la app con una actividad
  /// en curso (para redibujar la ruta); en los avisos de cada segundo es null.
  final List<Coordinates>? route;

  bool get isActive => phase != WalkSessionPhase.idle;

  WalkSessionSnapshot copyWith({
    WalkSessionPhase? phase,
    WalkPauseReason? pauseReason,
  }) {
    return WalkSessionSnapshot(
      phase: phase ?? this.phase,
      pauseReason: pauseReason ?? this.pauseReason,
      elapsed: elapsed,
      distanceMeters: distanceMeters,
      steps: steps,
      caloriesBurned: caloriesBurned,
      startLocation: startLocation,
      currentLocation: currentLocation,
      route: route,
    );
  }

  /// Misma foto con el recorrido adjunto (solo al responder walk.sync).
  WalkSessionSnapshot withRoute(List<Coordinates>? route) {
    return WalkSessionSnapshot(
      phase: phase,
      pauseReason: pauseReason,
      elapsed: elapsed,
      distanceMeters: distanceMeters,
      steps: steps,
      caloriesBurned: caloriesBurned,
      startLocation: startLocation,
      currentLocation: currentLocation,
      route: route,
    );
  }

  Map<String, dynamic> toMap() => {
    'phase': phase.name,
    'pauseReason': pauseReason.name,
    'elapsedSeconds': elapsed.inSeconds,
    'distanceMeters': _finite(distanceMeters),
    'steps': steps,
    'caloriesBurned': _finite(caloriesBurned),
    'startLocation': _coordinatesToList(startLocation),
    'currentLocation': _coordinatesToList(currentLocation),
    if (route != null) 'route': [for (final point in route!) _pair(point)],
  };

  factory WalkSessionSnapshot.fromMap(Map<dynamic, dynamic> map) {
    final rawRoute = map['route'];
    return WalkSessionSnapshot(
      phase: WalkSessionPhase.values.firstWhere(
        (value) => value.name == map['phase'],
        orElse: () => WalkSessionPhase.idle,
      ),
      pauseReason: WalkPauseReason.values.firstWhere(
        (value) => value.name == map['pauseReason'],
        orElse: () => WalkPauseReason.none,
      ),
      elapsed: Duration(seconds: (map['elapsedSeconds'] as num?)?.toInt() ?? 0),
      distanceMeters: (map['distanceMeters'] as num?)?.toDouble(),
      steps: (map['steps'] as num?)?.toInt(),
      caloriesBurned: (map['caloriesBurned'] as num?)?.toDouble(),
      startLocation: _coordinatesFromList(map['startLocation']),
      currentLocation: _coordinatesFromList(map['currentLocation']),
      route: rawRoute is List
          ? [for (final item in rawRoute) ?_coordinatesFromList(item)]
          : null,
    );
  }

  // JSON no admite NaN ni infinito: un valor así tumbaría el envío completo.
  static double? _finite(double? value) =>
      value != null && value.isFinite ? value : null;

  static List<double> _pair(Coordinates point) => [
    point.latitude,
    point.longitude,
  ];

  static List<double>? _coordinatesToList(Coordinates? point) =>
      point == null ? null : _pair(point);

  static Coordinates? _coordinatesFromList(Object? value) {
    if (value is! List || value.length < 2) return null;
    final latitude = (value[0] as num?)?.toDouble();
    final longitude = (value[1] as num?)?.toDouble();
    if (latitude == null || longitude == null) return null;
    return Coordinates(latitude: latitude, longitude: longitude);
  }
}
