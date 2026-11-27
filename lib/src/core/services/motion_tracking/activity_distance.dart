// CAMBIO (distancia): acumulado único de distancia para caminata y running
// (archivo nuevo).
//
// Antes la distancia cambiaba de fuente según hubiera señal GPS: podía saltar o
// incluso bajar. Ahora se suma lo que avanza el GPS y, sin señal, la estimación
// por pasos; al volver la señal se descuenta lo ya estimado. Nunca disminuye.

import 'dart:math' as math;

class ActivityDistance {
  double _total = 0;
  double _lastGps = 0;
  double _estimatedSinceGps = 0;

  double get total => _total;

  /// [gpsTotalMeters]: distancia acumulada que reporta el filtro GPS.
  void addGps(double gpsTotalMeters) {
    final delta = gpsTotalMeters - _lastGps;
    if (!delta.isFinite || delta <= 0) return;
    _lastGps = gpsTotalMeters;
    // El primer avance tras perder la señal cubre el mismo tramo que ya se
    // estimó con pasos: solo se suma lo que falte.
    _total += math.max(0.0, delta - _estimatedSinceGps);
    _estimatedSinceGps = 0;
  }

  /// Metros estimados mientras no hay señal confiable.
  void addEstimate(double meters) {
    if (!meters.isFinite || meters <= 0) return;
    _total += meters;
    _estimatedSinceGps += meters;
  }

  /// Al reanudar tras una pausa el GPS empieza un tramo nuevo, así que lo
  /// estimado antes ya no se descuenta.
  void closeSegment() => _estimatedSinceGps = 0;

  void reset() {
    _total = 0;
    _lastGps = 0;
    _estimatedSinceGps = 0;
  }
}
