// ONBOARDING · bloc (archivo nuevo).
//
// Controla si la bienvenida se ve y en qué paso va. Un fallo al leer o borrar
// la marca nunca debe estorbar el uso de la app.

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/usecase/onboarding/onboarding_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/onboarding_bloc/onboarding_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/onboarding_bloc/onboarding_state.dart';

class OnboardingBloc extends Bloc<OnboardingEvent, OnboardingState> {
  OnboardingBloc({required this.useCase, required this.stepCount})
    : super(const OnboardingHidden()) {
    on<LoadOnboardingEvent>(_onLoad);
    on<NextOnboardingStepEvent>(_onNext);
    on<PreviousOnboardingStepEvent>(_onPrevious);
    on<FinishOnboardingEvent>((event, emit) => _finish(emit));
  }

  final OnboardingUseCase useCase;
  final int stepCount;

  Future<void> _onLoad(
    LoadOnboardingEvent event,
    Emitter<OnboardingState> emit,
  ) async {
    try {
      if (stepCount > 0 && await useCase.isPending()) {
        emit(const OnboardingVisible(step: 0));
      }
    } catch (error) {
      debugPrint('No se pudo revisar la bienvenida: $error');
    }
  }

  Future<void> _onNext(
    NextOnboardingStepEvent event,
    Emitter<OnboardingState> emit,
  ) async {
    final current = state;
    if (current is! OnboardingVisible) return;

    if (current.step >= stepCount - 1) {
      await _finish(emit);
    } else {
      emit(OnboardingVisible(step: current.step + 1));
    }
  }

  void _onPrevious(
    PreviousOnboardingStepEvent event,
    Emitter<OnboardingState> emit,
  ) {
    final current = state;
    if (current is! OnboardingVisible || current.step == 0) return;
    emit(OnboardingVisible(step: current.step - 1));
  }

  Future<void> _finish(Emitter<OnboardingState> emit) async {
    if (state is! OnboardingVisible) return;

    // Primero se oculta: la persona no espera a que se guarde.
    emit(const OnboardingHidden());
    try {
      await useCase.complete();
    } catch (error) {
      debugPrint('No se pudo guardar que la bienvenida ya se vio: $error');
    }
  }
}
