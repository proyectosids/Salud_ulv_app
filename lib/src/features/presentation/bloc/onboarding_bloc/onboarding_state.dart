// ONBOARDING · estados (archivo nuevo).

abstract class OnboardingState {
  const OnboardingState();
}

/// No hay nada que mostrar.
class OnboardingHidden extends OnboardingState {
  const OnboardingHidden();
}

class OnboardingVisible extends OnboardingState {
  const OnboardingVisible({required this.step});

  /// Paso actual (0 = el primero).
  final int step;
}
