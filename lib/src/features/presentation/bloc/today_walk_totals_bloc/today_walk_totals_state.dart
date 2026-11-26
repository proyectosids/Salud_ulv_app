// UC-202 · Fase 2: estados del progreso de hoy en el Home.

import 'package:salud_ulv_app/src/core/usecase/exercises/get_today_walk_totals.dart';

abstract class TodayWalkTotalsState {
  const TodayWalkTotalsState();
}

class TodayWalkTotalsInitial extends TodayWalkTotalsState {
  const TodayWalkTotalsInitial();
}

class TodayWalkTotalsLoaded extends TodayWalkTotalsState {
  const TodayWalkTotalsLoaded(this.totals);

  final TodayWalkTotals totals;
}
