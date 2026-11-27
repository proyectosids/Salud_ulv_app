// CAMBIO (cálculos): distancia y tiempo de los últimos segundos de una actividad
// (archivo nuevo).
//
// El GPS avanza a saltos: medir el ritmo o la velocidad en 2 segundos da cifras
// falsas. Por eso el ritmo de cada muestra y las calorías de ciclismo usan una
// ventana más larga.

import 'dart:collection';

class RecentMovement {
  RecentMovement({this.window = const Duration(seconds: 15)}) {
    reset();
  }

  final Duration window;

  final Queue<({Duration elapsed, double meters})> _points = Queue();

  /// [elapsed] es el tiempo de la actividad (sin pausas) y [meters] la distancia
  /// total recorrida hasta ese momento.
  void add(Duration elapsed, double meters) {
    _points.add((elapsed: elapsed, meters: meters));
    // Se conserva el punto más nuevo que ya tenga la antigüedad de la ventana.
    while (_points.length > 2 &&
        _points.elementAt(1).elapsed <= elapsed - window) {
      _points.removeFirst();
    }
  }

  Duration get duration => _points.last.elapsed - _points.first.elapsed;

  double get distanceMeters => _points.last.meters - _points.first.meters;

  double get speedKmh {
    final milliseconds = duration.inMilliseconds;
    return milliseconds > 0 ? distanceMeters / milliseconds * 3600 : 0;
  }

  /// La actividad empieza en el segundo 0 con 0 metros.
  void reset() {
    _points
      ..clear()
      ..add((elapsed: Duration.zero, meters: 0));
  }
}
