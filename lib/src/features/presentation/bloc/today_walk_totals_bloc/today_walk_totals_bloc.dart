// UC-202 · Fase 2: bloc del progreso de hoy en el Home.

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_today_walk_totals.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/today_walk_totals_bloc/today_walk_totals_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/today_walk_totals_bloc/today_walk_totals_state.dart';

class TodayWalkTotalsBloc
    extends Bloc<TodayWalkTotalsEvent, TodayWalkTotalsState> {
  TodayWalkTotalsBloc({required this.useCase})
    : super(const TodayWalkTotalsInitial()) {
    on<LoadTodayWalkTotalsEvent>(_onLoad);
  }

  final GetTodayWalkTotalsUseCase useCase;

  Future<void> _onLoad(
    LoadTodayWalkTotalsEvent event,
    Emitter<TodayWalkTotalsState> emit,
  ) async {
    try {
      emit(TodayWalkTotalsLoaded(await useCase.execute()));
    } catch (error) {
      // El progreso del día es informativo: si falla se muestra en ceros.
      debugPrint('Could not read today walk totals: $error');
      emit(const TodayWalkTotalsLoaded(TodayWalkTotals()));
    }
  }
}
