// ONBOARDING · CAPA SOBRE LA APP (archivo nuevo)
//
// Pone la bienvenida ENCIMA de [child] (MainWrapper): fondo oscurecido y una
// tarjeta de cristal con el CustomStepper. El contenido de cada paso está en
// onboarding_steps.dart; cuándo se muestra lo decide OnboardingBloc.
//
// Mientras se ve, no se puede tocar lo de atrás ni salir con "atrás" (ese botón
// regresa un paso). Solo se cierra con "Omitir" o "Comenzar".
//
// CAMBIOS (ver bienvenida otra vez): nueva función [showOnboardingReplay], que
// muestra la misma tarjeta encima de la pantalla actual (Perfil) cuando la
// persona la pide. OnboardingOverlay y la tarjeta no cambiaron.

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/usecase/onboarding/onboarding_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/onboarding_bloc/onboarding_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/onboarding_bloc/onboarding_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/onboarding_bloc/onboarding_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/onboarding/onboarding_steps.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/stepper.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/svg_widget.dart';

/// Opacidad de la tarjeta: más sólida que el cristal del mapa (kGlassOpacity)
/// porque aquí hay texto para leer encima de otra pantalla.
const double kOnboardingGlassOpacity = 0.7;

/// Cuánto se oscurece la pantalla de atrás. Más alto, la tarjeta clara se ve
/// gris porque deja pasar ese oscurecido.
const double kOnboardingScrimOpacity = 0.4;

const double _imageSize = 150;
const double _maxCardWidth = 420;

class OnboardingOverlay extends StatelessWidget {
  const OnboardingOverlay({
    super.key,
    required this.useCase,
    required this.enabled,
    required this.child,
    this.steps = onboardingSteps,
  });

  final OnboardingUseCase useCase;

  /// false: nunca se muestra (p. ej. mientras no se sabe el rol o es Admin).
  final bool enabled;

  final Widget child;
  final List<OnboardingStep> steps;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          OnboardingBloc(useCase: useCase, stepCount: steps.length)
            ..add(const LoadOnboardingEvent()),
      // [child] va siempre primero en el Stack: mostrar u ocultar la bienvenida
      // no lo vuelve a crear.
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          BlocBuilder<OnboardingBloc, OnboardingState>(
            builder: (context, state) {
              if (!enabled || state is! OnboardingVisible) {
                return const SizedBox.shrink();
              }
              return _OnboardingCard(steps: steps, step: state.step);
            },
          ),
        ],
      ),
    );
  }
}

/// CAMBIO (ver bienvenida otra vez): abre la bienvenida desde el primer paso
/// como una ruta transparente sobre la pantalla actual y la cierra con "Omitir"
/// o "Comenzar". No usa ni modifica la marca de bienvenida pendiente.
Future<void> showOnboardingReplay(
  BuildContext context, {
  required OnboardingUseCase useCase,
  List<OnboardingStep> steps = onboardingSteps,
}) async {
  if (steps.isEmpty) return;

  // Navegador raíz: también debe tapar una barra de navegación, si la hay.
  await Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      opaque: false,
      // Sin transición, como al aparecer tras el registro (además el desenfoque
      // del cristal no se ve bien dentro de un desvanecido).
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => BlocProvider(
        create: (_) =>
            OnboardingBloc(useCase: useCase, stepCount: steps.length)
              ..add(const ReplayOnboardingEvent()),
        child: BlocConsumer<OnboardingBloc, OnboardingState>(
          listener: (context, state) {
            if (state is OnboardingHidden) Navigator.of(context).pop();
          },
          builder: (context, state) => state is OnboardingVisible
              ? _OnboardingCard(steps: steps, step: state.step)
              : const SizedBox.shrink(),
        ),
      ),
    ),
  );
}

class _OnboardingCard extends StatelessWidget {
  const _OnboardingCard({required this.steps, required this.step});

  final List<OnboardingStep> steps;
  final int step;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final bloc = context.read<OnboardingBloc>();
    final current = steps[step];
    final isLast = step == steps.length - 1;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) bloc.add(const PreviousOnboardingStepEvent());
      },
      // Los lectores de pantalla tampoco deben leer lo de atrás.
      child: BlockSemantics(
        child: Stack(
          children: [
            ModalBarrier(
              dismissible: false,
              color: Colors.black.withValues(alpha: kOnboardingScrimOpacity),
            ),
            SafeArea(
              child: Center(
                // Con pantalla pequeña o letra grande la tarjeta se desplaza.
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(spacing.lg),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _maxCardWidth),
                    child: Material(
                      type: MaterialType.transparency,
                      child: CustomStepper(
                        glass: true,
                        glassOpacity: kOnboardingGlassOpacity,
                        showStepHeader: false,
                        currentStep: step,
                        stepTitles: [for (final item in steps) item.title],
                        stepContent: _StepContent(step: current),
                        continueLabel: isLast ? 'Comenzar' : 'Siguiente',
                        onContinue: () =>
                            bloc.add(const NextOnboardingStepEvent()),
                        onCancel: () =>
                            bloc.add(const PreviousOnboardingStepEvent()),
                        dismissLabel: 'Omitir',
                        onDismiss: () =>
                            bloc.add(const FinishOnboardingEvent()),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepContent extends StatelessWidget {
  const _StepContent({required this.step});

  final OnboardingStep step;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: _imageSize,
          child: Center(
            child: step.imageAsset.endsWith('.svg')
                ? SvgColorAsset(
                    assetPath: step.imageAsset,
                    size: _imageSize,
                    color: context.colors.tertiary,
                  )
                // Las fotos llevan las esquinas redondeadas.
                : ClipRRect(
                    borderRadius: BorderRadius.circular(spacing.radiusMd),
                    child: Image.asset(step.imageAsset, fit: BoxFit.contain),
                  ),
          ),
        ),
        SizedBox(height: spacing.lg),
        CustomTextWidget(
          label: step.title,
          fontSize: context.fontsSize.title,
          fontWeight: FontWeight.w800,
          textAlign: TextAlign.center,
        ),
        SizedBox(height: spacing.sm),
        CustomTextWidget(
          label: step.description,
          fontSize: context.fontsSize.caption,
          color: context.colors.textSecondary,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
