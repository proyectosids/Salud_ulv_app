// UC-202 · DETECTOR DE MOVIMIENTO REAL DE LA CAMINATA (archivo nuevo)
//
// Responde dos preguntas con los datos que el motor de la caminata ya calcula:
//
//  1. Mientras la actividad está en marcha: ¿hubo movimiento desde la última
//     vez? Sí si aumentaron los pasos o la distancia. Los pasos y la distancia
//     que entrega el motor ya pasaron por los filtros de GPS y de fusión de
//     sensores (que descartan pasos con el GPS quieto y saltos imposibles), así
//     que un teléfono que se sacude sobre la mesa no cuenta como movimiento.
//
//  2. Mientras está pausada por inactividad (sensores y GPS apagados, solo
//     queda el podómetro del sistema): ¿la persona volvió a caminar? Sí si el
//     podómetro suma [burstSteps] pasos dentro de [burstWindow]. Una ráfaga
//     exige varios pasos seguidos para no reanudar por un golpe aislado.
//
// Dart puro y sin reloj propio (recibe la hora) para probarlo sin esperar.

class WalkMovementMonitor {
  WalkMovementMonitor({
    this.minimumDistanceDelta = 1.0,
    this.burstSteps = 10,
    this.burstWindow = const Duration(seconds: 15),
  });

  /// Metros mínimos de avance entre dos lecturas para contarlos como movimiento.
  final double minimumDistanceDelta;

  /// Pasos seguidos que reanudan una actividad pausada por inactividad.
  final int burstSteps;

  /// Ventana de tiempo en la que deben sumarse [burstSteps] pasos.
  final Duration burstWindow;

  int? _lastSteps;
  double? _lastDistance;
  final List<({DateTime at, int steps})> _burst = [];

  /// Fija la referencia con los totales actuales (al empezar o reanudar), para
  /// que lo acumulado hasta ahora no cuente como movimiento nuevo.
  void reset({int steps = 0, double distanceMeters = 0}) {
    _lastSteps = steps;
    _lastDistance = distanceMeters;
    _burst.clear();
  }

  /// Con la actividad en marcha. [steps] y [distanceMeters] son totales de la
  /// actividad. Devuelve true si hubo movimiento desde la lectura anterior.
  bool observe({required int steps, required double distanceMeters}) {
    final previousSteps = _lastSteps;
    final previousDistance = _lastDistance;
    _lastSteps = steps;
    _lastDistance = distanceMeters;

    // Primera lectura: solo fija la referencia.
    if (previousSteps == null || previousDistance == null) return false;

    final stepped = steps > previousSteps;
    final advanced = distanceMeters - previousDistance >= minimumDistanceDelta;
    return stepped || advanced;
  }

  /// Con la actividad pausada por inactividad. [cumulativeSteps] es el total
  /// que reporta el podómetro del sistema (solo crece). Devuelve true cuando
  /// hay una ráfaga de pasos: la persona volvió a caminar.
  bool observePausedSteps(int cumulativeSteps, DateTime now) {
    _burst.add((at: now, steps: cumulativeSteps));
    _burst.removeWhere((entry) => now.difference(entry.at) > burstWindow);
    return cumulativeSteps - _burst.first.steps >= burstSteps;
  }

  void clearBurst() => _burst.clear();
}
