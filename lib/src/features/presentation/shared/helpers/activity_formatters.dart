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

// UC-204 · textos de las tarjetas y encabezados del historial completo.

const _monthNames = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
];

const _weekdayNames = [
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];

/// "septiembre 2026".
String formatMonthYear(DateTime date) =>
    '${_monthNames[date.month - 1]} ${date.year}';

/// Abreviatura de mes: "sep".
String formatShortMonth(int month) => _monthNames[month - 1].substring(0, 3);

/// Abreviatura de día (1 = lunes): "Lun".
String formatShortWeekday(int weekday) =>
    _weekdayNames[weekday - 1].substring(0, 3);

/// "Martes Mañana", "Miércoles Tarde", "Viernes Noche".
String formatWeekdayMoment(DateTime date) {
  final moment = date.hour < 12
      ? 'Mañana'
      : date.hour < 19
      ? 'Tarde'
      : 'Noche';
  return '${_weekdayNames[date.weekday - 1]} $moment';
}

/// "00:29" (horas y minutos).
String formatHoursMinutes(Duration duration) =>
    '${duration.inHours.toString().padLeft(2, '0')}:'
    '${(duration.inMinutes % 60).toString().padLeft(2, '0')}';
