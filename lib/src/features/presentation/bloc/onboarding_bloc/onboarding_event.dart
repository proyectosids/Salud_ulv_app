// ONBOARDING · eventos (archivo nuevo).

abstract class OnboardingEvent {
  const OnboardingEvent();
}

/// Averigua si toca mostrar la bienvenida.
class LoadOnboardingEvent extends OnboardingEvent {
  const LoadOnboardingEvent();
}

/// Botón principal: siguiente paso, o terminar si ya es el último.
class NextOnboardingStepEvent extends OnboardingEvent {
  const NextOnboardingStepEvent();
}

class PreviousOnboardingStepEvent extends OnboardingEvent {
  const PreviousOnboardingStepEvent();
}

/// "Omitir": cierra la bienvenida y no vuelve a salir.
class FinishOnboardingEvent extends OnboardingEvent {
  const FinishOnboardingEvent();
}
