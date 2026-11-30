import 'package:salud_ulv_app/src/core/models/group.dart';

// UC-402: ranking, sumatoria y aporte de la persona. Caminata se mide en pasos;
// running y ciclismo en metros.
// Rediseño: periodo año, puntos para la gráfica de línea y podio.

enum ProgressPeriod { week, month, year }

class RankedMember {
  const RankedMember(this.member, this.type, this.activity);

  final GroupParticipant member;
  final ActivityGroupType type;

  /// null: sin registros en el periodo.
  final MemberActivity? activity;
}

class ProgressBar {
  const ProgressBar(this.label, this.value);

  final String label;
  final double value;
}

double _measure(ActivityGroupType type, int? steps, double meters) =>
    type == ActivityGroupType.walk ? (steps ?? 0).toDouble() : meters;

MemberActivity? _activityOf(GroupParticipant member, ActivityGroupType type, ProgressPeriod period) {
  final totals = member.totals[type];
  return switch (period) {
    ProgressPeriod.week => totals?.week,
    ProgressPeriod.month => totals?.month,
    ProgressPeriod.year => totals?.year,
  };
}

/// De mayor a menor; sin registros al final (en empates se conserva el orden).
List<RankedMember> rankMembers(
  List<GroupParticipant> members,
  ActivityGroupType type,
  ProgressPeriod period,
) {
  double score(RankedMember entry) => entry.activity == null
      ? -1
      : _measure(type, entry.activity!.steps, entry.activity!.distanceMeters);

  final indexed = [
    for (var i = 0; i < members.length; i++)
      (i, RankedMember(members[i], type, _activityOf(members[i], type, period))),
  ];
  indexed.sort((a, b) {
    final byScore = score(b.$2).compareTo(score(a.$2));
    return byScore != 0 ? byScore : a.$1.compareTo(b.$1);
  });
  return [for (final (_, entry) in indexed) entry];
}

/// Suma de todos los integrantes en el periodo.
double groupTotal(List<GroupParticipant> members, ActivityGroupType type, ProgressPeriod period) =>
    rankMembers(members, type, period).fold(
      0,
      (total, entry) => total +
          (entry.activity == null
              ? 0
              : _measure(type, entry.activity!.steps, entry.activity!.distanceMeters)),
    );

/// Lo aportado por quien mira.
double myTotal(List<GroupParticipant> members, ActivityGroupType type, ProgressPeriod period) =>
    groupTotal(members.where((member) => member.isMe).toList(), type, period);

/// Pasos y distancia sumados de esos integrantes en el periodo.
MemberActivity sumActivity(
  Iterable<GroupParticipant> members,
  ActivityGroupType type,
  ProgressPeriod period,
) {
  var steps = 0;
  var meters = 0.0;
  for (final member in members) {
    final activity = _activityOf(member, type, period);
    steps += activity?.steps ?? 0;
    meters += activity?.distanceMeters ?? 0;
  }
  return MemberActivity(steps: steps, distanceMeters: meters);
}

/// Hasta tres integrantes con actividad, en orden. Quien está en cero no sube.
List<RankedMember> podiumOf(List<RankedMember> ranking) => [
  for (final entry in ranking.take(3))
    if (entry.activity != null &&
        _measure(entry.type, entry.activity!.steps, entry.activity!.distanceMeters) > 0)
      entry,
];

/// Semana: un valor por día (L a D). Mes: uno por cada bloque de 7 días. Año:
/// uno por mes. Con [distance], caminata entrega metros en lugar de pasos.
List<ProgressBar> progressBars(
  GroupProgress progress,
  ActivityGroupType type,
  ProgressPeriod period, {
  bool distance = false,
}) {
  double value(ProgressDay item) =>
      distance ? item.distanceMeters : _measure(type, item.steps, item.distanceMeters);
  if (period == ProgressPeriod.year) {
    const months = ['E', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];
    final totals = List<double>.filled(months.length, 0);
    for (final item in progress.monthlySeries[type] ?? const <ProgressDay>[]) {
      if (item.date.year != progress.year?.start.year) continue;
      totals[item.date.month - 1] += value(item);
    }
    return [for (var i = 0; i < months.length; i++) ProgressBar(months[i], totals[i])];
  }
  final range = period == ProgressPeriod.week ? progress.week : progress.month;
  // En UTC para que un cambio de horario no mueva un día de barra.
  DateTime day(DateTime date) => DateTime.utc(date.year, date.month, date.day);
  final start = day(range.start);
  final days = day(range.end).difference(start).inDays + 1;
  const weekdays = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
  final labels = period == ProgressPeriod.week
      ? weekdays
      : [for (var i = 0; i < (days / 7).ceil(); i++) 'S${i + 1}'];
  final values = List<double>.filled(labels.length, 0);

  for (final item in progress.series[type] ?? const <ProgressDay>[]) {
    final offset = day(item.date).difference(start).inDays;
    if (offset < 0 || offset >= days) continue;
    final index = period == ProgressPeriod.week ? offset : offset ~/ 7;
    values[index] += value(item);
  }
  return [for (var i = 0; i < labels.length; i++) ProgressBar(labels[i], values[i])];
}
