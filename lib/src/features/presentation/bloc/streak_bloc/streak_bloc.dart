import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/streak_bloc/streak_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/streak_bloc/streak_state.dart';

class StreakBloc extends Bloc<StreakEvent, StreakState> {
  StreakBloc({required this.useCase}) : super(const StreakInitial()) {
    on<LoadStreakEvent>((event, emit) async {
      try {
        // Al refrescar se conserva lo que ya se ve hasta tener lo nuevo.
        emit(StreakLoaded(await useCase.execute()));
      } catch (e) {
        debugPrint(e.toString());
        emit(const StreakError('No se pudo calcular tu racha'));
      }
    });
  }

  final IGetStreakUseCase useCase;
}
