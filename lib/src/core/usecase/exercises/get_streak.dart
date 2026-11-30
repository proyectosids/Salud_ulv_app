// RACHA DE ACTIVIDAD (archivo nuevo, UC-209)
//
// Un día cuenta si tiene al menos una actividad guardada (caminata, running o
// ciclismo, manual o automática). Todo se calcula con lo guardado en el
// teléfono.

import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/models/streak.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/excercise_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';

class GetStreakUseCase implements IGetStreakUseCase {
  const GetStreakUseCase(this.repos, this.currentUserSession, {this.clock});

  final List<IExerciseLocalRepo> repos;
  final ICurrentUserSession currentUserSession;

  /// Fecha y hora actuales; se reemplaza en las pruebas.
  final DateTime Function()? clock;

  @override
  Future<StreakSummary> execute() async {
    final userUUID = await currentUserSession.getCurrentUserUUID();
    final now = clock?.call() ?? DateTime.now();
    if (userUUID == null) return buildStreak(const [], now);

    final all = await Future.wait(repos.map((repo) => repo.getAll(userUUID)));
    return buildStreak([for (final list in all) ...?list], now);
  }
}

/// Solo la fecha. Se suma y resta por día de calendario (no por 24 horas) para
/// que un cambio de horario no corra el día.
DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);

DateTime _addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

StreakSummary buildStreak(List<IPhysicalActivity> activities, DateTime now) {
  final today = _day(now);
  final monday = _addDays(today, DateTime.monday - today.weekday);

  final activeDays = <DateTime>{};
  var distance = 0.0;
  var duration = Duration.zero;
  var calories = 0.0;

  for (final activity in activities) {
    final registeredAt = activity.registeredAt;
    if (registeredAt == null) continue;
    final day = _day(registeredAt.toLocal());
    if (day.isAfter(today)) continue;
    activeDays.add(day);

    if (!day.isBefore(monday)) {
      if (activity is IAerobics) distance += activity.distance ?? 0;
      duration += activity.duration ?? Duration.zero;
      calories += activity.caloriesBurned ?? 0;
    }
  }

  final sorted = activeDays.toList()..sort();

  var best = 0;
  var run = 0;
  DateTime? previous;
  for (final day in sorted) {
    run = previous != null && _addDays(previous, 1) == day ? run + 1 : 1;
    if (run > best) best = run;
    previous = day;
  }

  // Hoy todavía puede completarse: sin actividad hoy, se cuenta desde ayer.
  final activeToday = activeDays.contains(today);
  var cursor = activeToday ? today : _addDays(today, -1);
  var current = 0;
  while (activeDays.contains(cursor)) {
    current++;
    cursor = _addDays(cursor, -1);
  }

  final first = sorted.isEmpty ? null : sorted.first;

  final week = [
    for (var i = 0; i < 7; i++)
      () {
        final date = _addDays(monday, i);
        final status = activeDays.contains(date)
            ? StreakDayStatus.active
            : date == today
            ? StreakDayStatus.pending
            : date.isAfter(today)
            ? StreakDayStatus.future
            : first != null && date.isAfter(first)
            ? StreakDayStatus.missed
            : StreakDayStatus.none;
        return StreakDay(date: date, status: status, isToday: date == today);
      }(),
  ];

  return StreakSummary(
    current: current,
    best: best,
    hasHistory: activeDays.isNotEmpty,
    activeToday: activeToday,
    week: week,
    weekDistanceMeters: distance,
    weekDuration: duration,
    weekCalories: calories,
  );
}
