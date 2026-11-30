import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/activity_formatters.dart';

// UC-401 · TEXTOS DE LOS GRUPOS (archivo nuevo)

/// 12345 → "12,345 pasos".
String formatSteps(int steps) =>
    '${formatCount(steps)} ${steps == 1 ? 'paso' : 'pasos'}';

/// 12345 → "12,345".
String formatCount(int value) {
  final digits = value.toString();
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(',');
    grouped.write(digits[i]);
  }
  return '$grouped';
}

/// "Semana del 16 al 22 de noviembre" (o "del 30 de noviembre al 6 de
/// diciembre" cuando cruza de mes).
String formatWeekRange(ActivityWeek week) {
  const months = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];
  final start = week.start;
  final end = week.end;
  final from = start.month == end.month
      ? '${start.day}'
      : '${start.day} de ${months[start.month - 1]}';
  return 'Semana del $from al ${end.day} de ${months[end.month - 1]}';
}

/// "Noviembre 2026".
String formatMonth(DateTime month) {
  const months = [
    'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', 'Julio',
    'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
  ];
  return '${months[month.month - 1]} ${month.year}';
}

/// Pasos en caminata y kilómetros en running y ciclismo (rediseño del ranking).
String formatActivityFigure(ActivityGroupType type, MemberActivity? activity) =>
    type == ActivityGroupType.walk
    ? formatSteps(activity?.steps ?? 0)
    : formatKilometers(activity?.distanceMeters);

/// "Elige tu vicerrectoría", o "Elige tu grupo" si el nivel mezcla varios.
String groupLevelTitle(List<IGroup> level) {
  final names = level.map((group) => (group.levelName ?? '').trim()).toSet();
  if (names.length != 1 || names.first.isEmpty) return 'Elige tu grupo';
  return 'Elige tu ${names.first.toLowerCase()}';
}
