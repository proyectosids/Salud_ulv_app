// UC-202 · Fase 2: totales de caminata de HOY (archivo nuevo)
//
// Suma las caminatas guardadas hoy (manuales y automáticas) para mostrar el
// progreso del día en el Home cuando el registro automático está activo.

import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/excercise_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';

class TodayWalkTotals {
  const TodayWalkTotals({
    this.steps = 0,
    this.distanceMeters = 0,
    this.calories = 0,
    this.duration = Duration.zero,
    this.walks = 0,
  });

  final int steps;
  final double distanceMeters;
  final double calories;
  final Duration duration;
  final int walks;
}

class GetTodayWalkTotalsUseCase {
  GetTodayWalkTotalsUseCase(
    this._repo,
    this._session, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final IExerciseLocalRepo _repo;
  final ICurrentUserSession _session;
  final DateTime Function() _clock;

  Future<TodayWalkTotals> execute() async {
    final userUUID = await _session.getCurrentUserUUID();
    if (userUUID == null) return const TodayWalkTotals();

    final today = _clock();
    final all = await _repo.getAll(userUUID) ?? const <IPhysicalActivity>[];

    var steps = 0;
    var distance = 0.0;
    var calories = 0.0;
    var duration = Duration.zero;
    var walks = 0;

    for (final activity in all.whereType<Walk>()) {
      final at = activity.registeredAt?.toLocal();
      if (at == null ||
          at.year != today.year ||
          at.month != today.month ||
          at.day != today.day) {
        continue;
      }
      walks++;
      steps += activity.steps ?? 0;
      distance += activity.distance ?? 0;
      calories += activity.caloriesBurned ?? 0;
      duration += activity.duration ?? Duration.zero;
    }

    return TodayWalkTotals(
      steps: steps,
      distanceMeters: distance,
      calories: calories,
      duration: duration,
      walks: walks,
    );
  }
}
