// ONBOARDING · eventos (archivo nuevo).

abstract class OnboardingEvent {
  const OnboardingEvent();
}

/// Averigua si toca mostrar la bienvenida.
class LoadOnboardingEvent extends OnboardingEvent {
  const LoadOnboardingEvent();
}

/// CAMBIO (ver bienvenida otra vez): la muestra porque la persona la pidió, sin
/// mirar ni tocar la marca de bienvenida pendiente.
class ReplayOnboardingEvent extends OnboardingEvent {
  const ReplayOnboardingEvent();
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
