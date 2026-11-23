import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';

// UC-203 · FORMATEADORES DE ACTIVIDAD (archivo nuevo)
// Textos de distancia, tiempo, ritmo y velocidad compartidos por las
// pantallas de caminata, running y ciclismo. Antes vivían privados dentro de
// la pantalla de caminatas; se movieron aquí para no copiarlos tres veces.

/// Metros → "3.40 km".
String formatKilometers(double? meters) =>
    '${((meters ?? 0) / 1000).toStringAsFixed(2)} km';

/// "25:02 min" (o "1:05:10 h" si dura más de una hora).
String formatDurationLabel(Duration duration) =>
    '${formatDuration(duration)} ${duration.inHours > 0 ? 'h' : 'min'}';

/// Ritmo en minutos decimales → "12:34 /km"; "--" si no hay dato.
String formatPaceLabel(double? pace) {
  if (pace == null || !pace.isFinite || pace <= 0) return '--';
  var minutes = pace.floor();
  var seconds = ((pace - minutes) * 60).round();
  if (seconds == 60) {
    minutes += 1;
    seconds = 0;
  }
  return '$minutes:${seconds.toString().padLeft(2, '0')} /km';
}

/// Velocidad en m/s → "10.8 km/h"; "--" si no hay dato.
String formatSpeedKmh(double? metersPerSecond) {
  if (metersPerSecond == null || !metersPerSecond.isFinite) return '--';
  return '${(metersPerSecond * 3.6).toStringAsFixed(1)} km/h';
}
