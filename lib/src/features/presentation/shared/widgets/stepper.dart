
import 'package:flutter/material.dart';

import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/glass_surface.dart'; // ONBOARDING
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

// CAMBIOS (onboarding): opciones nuevas, todas apagadas por defecto para que
// las pantallas que ya usan el stepper se vean igual.
//  - [CustomStepper.glass] / [CustomStepper.glassOpacity]: envuelve el stepper
//    en el fondo de cristal del proyecto (GlassSurface).
//  - [CustomStepper.showStepHeader]: con false deja solo las barras (o números),
//    sin "PASO X DE N", porcentaje, título ni descripción.
//  - [CustomStepper.dismissLabel] / [CustomStepper.onDismiss]: botón de texto
//    debajo de los botones de navegación (p. ej. "Omitir").
//  - [CustomStepIndicator.showHeader]: lo usa [CustomStepper.showStepHeader].
//
// CAMBIO (contraste): el texto y el indicador de carga del botón principal usan
// el color del tema que más contrasta con el botón. Antes siempre textAlt, que
// en tema oscuro es casi negro y no se leía sobre el azul.
enum StepperOrientation { horizontal, vertical }

class CustomStepper extends StatelessWidget {
  const CustomStepper({
    super.key,
    required this.currentStep,
    required this.stepTitles,
    required this.stepContent,
    required this.onContinue,
    required this.onCancel,
    this.stepDescriptions = const [],
    this.isLoading = false,
    this.continueLabel,
    this.titleSize,
    this.mainColor,
    this.btnTextColor,
    this.showStepNumbers = false,
    this.orientation = StepperOrientation.horizontal,

    // Nuevas opciones
    this.showProgressPercentage = true,
    this.title,
    this.description = const [],
    this.expand = false,

    // ONBOARDING
    this.glass = false,
    this.glassOpacity = kGlassOpacity,
    this.showStepHeader = true,
    this.dismissLabel,
    this.onDismiss,
  });

  final int currentStep;
  final List<String> stepTitles;
  final List<String> stepDescriptions;
  final Widget stepContent;
  final VoidCallback onContinue;
  final VoidCallback? onCancel;

  final bool isLoading;
  final String? continueLabel;
  final double? titleSize;
  final Color? mainColor;
  final Color? btnTextColor;

  final bool showStepNumbers;
  final StepperOrientation orientation;

  final bool showProgressPercentage;
  final Widget? title;
  final List<Widget> description;
  final bool expand;

  /// true: fondo de cristal alrededor de todo el stepper.
  final bool glass;

  /// Opacidad del cristal (solo con [glass]).
  final double glassOpacity;

  /// false: sin "PASO X DE N", porcentaje, título ni descripción del paso.
  final bool showStepHeader;

  /// Texto del botón inferior. Solo aparece si también hay [onDismiss].
  final String? dismissLabel;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final fontSize = context.fonts;

    final totalSteps = stepTitles.length;

    if (totalSteps == 0) return stepContent;

    final activeStep = currentStep.clamp(0, totalSteps - 1);
    final isLastStep = activeStep == totalSteps - 1;

    final primaryColor = mainColor ?? colors.tertiary;
    final buttonTextColor = btnTextColor ?? colors.textSecondary;
    // CAMBIO (contraste): color de lo que va DENTRO del botón principal.
    final onButtonColor = _mostReadableOn(primaryColor, [
      colors.textAlt,
      colors.textPrimary,
    ]);

    final body = Column(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Título general.
        if (title != null) ...[
          title!,
          SizedBox(height: spacing.lg),
        ],

        // Descripción general.
        if (description.isNotEmpty) ...[
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: description,
          ),
          SizedBox(height: spacing.lg),
        ],

        // Indicador de progreso.
        CustomStepIndicator(
          currentStep: activeStep,
          stepTitles: stepTitles,
          stepDescriptions: stepDescriptions,
          titleSize: titleSize,
          mainColor: primaryColor,
          showStepNumbers: showStepNumbers,
          orientation: orientation,
          showProgressPercentage: showProgressPercentage,
          showHeader: showStepHeader, // ONBOARDING
        ),

        SizedBox(height: spacing.lg),

        // Contenido del paso actual.
        if (expand)
          Expanded(
            child: _buildAnimatedContent(activeStep),
          )
        else
          _buildAnimatedContent(activeStep),

        SizedBox(height: spacing.lg),

        // Botones de navegación.
        Row(
          children: [
            if (activeStep > 0) ...[
              Expanded(
                child: OutlinedButton(
                  onPressed: isLoading ? null : onCancel,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: buttonTextColor,
                    side: BorderSide(color: colors.border),
                    padding: EdgeInsets.symmetric(
                      vertical: spacing.sm + 4,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        spacing.radiusMd,
                      ),
                    ),
                  ),
                  child: Text(
                    'Atrás',
                    style: TextStyle(
                      fontSize: fontSize.caption,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              SizedBox(width: spacing.sm),
            ],

            Expanded(
              flex: 2,
              child: SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: isLoading ? null : onContinue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: colors.textPrimary,
                    disabledBackgroundColor:
                        primaryColor.withValues(alpha: 0.5),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        spacing.radiusMd,
                      ),
                    ),
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: isLoading
                        ? SizedBox(
                            key: const ValueKey('loading'),
                            height: 19,
                            width: 19,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: onButtonColor,
                            ),
                          )
                        : Text(
                            key: const ValueKey('label'),
                            continueLabel ??
                                (isLastStep ? 'Enviar' : 'Continuar'),
                            style: TextStyle(
                              fontSize: context.fontsSize.caption,
                              fontWeight: FontWeight.w700,
                              color: onButtonColor,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),

        // ONBOARDING: botón para cerrar sin terminar los pasos.
        if (dismissLabel != null && onDismiss != null) ...[
          SizedBox(height: spacing.xs),
          TextButton(
            onPressed: isLoading ? null : onDismiss,
            style: TextButton.styleFrom(foregroundColor: buttonTextColor),
            child: Text(
              dismissLabel!,
              style: TextStyle(
                fontSize: fontSize.caption,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );

    // ONBOARDING: fondo de cristal opcional.
    if (!glass) return body;
    return GlassSurface(
      padding: EdgeInsets.all(spacing.lg),
      opacity: glassOpacity,
      child: body,
    );
  }

  /// De [options], el color con mayor contraste sobre [background] (WCAG).
  static Color _mostReadableOn(Color background, List<Color> options) {
    double contrast(Color color) {
      final a = color.computeLuminance() + 0.05;
      final b = background.computeLuminance() + 0.05;
      return a > b ? a / b : b / a;
    }

    return options.reduce((x, y) => contrast(y) > contrast(x) ? y : x);
  }

  Widget _buildAnimatedContent(int activeStep) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.025, 0),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: KeyedSubtree(
        key: ValueKey(activeStep),
        child: stepContent,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// CustomStepIndicator
// ─────────────────────────────────────────────────────────

class CustomStepIndicator extends StatelessWidget {
  const CustomStepIndicator({
    super.key,
    required this.currentStep,
    required this.stepTitles,
    this.stepDescriptions = const [],
    this.titleSize,
    this.mainColor,
    this.showStepNumbers = true,
    this.orientation = StepperOrientation.horizontal,
    this.showProgressPercentage = true,
    this.showHeader = true, // ONBOARDING
  });

  final int currentStep;
  final List<String> stepTitles;
  final List<String> stepDescriptions;
  final double? titleSize;
  final Color? mainColor;
  final bool showStepNumbers;
  final StepperOrientation orientation;
  final bool showProgressPercentage;

  /// Solo en horizontal: con false se dibujan únicamente las barras o números.
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    if (stepTitles.isEmpty) return const SizedBox.shrink();

    final activeStep = currentStep.clamp(0, stepTitles.length - 1);
    final primaryColor = mainColor ?? colors.tertiary;

    if (orientation == StepperOrientation.vertical) {
      return _buildVerticalIndicator(
        context,
        activeStep,
        primaryColor,
      );
    }

    return _buildHorizontalIndicator(
      context,
      activeStep,
      primaryColor,
    );
  }

  // ───────────────────────────────────────────────────────
  // Horizontal
  // ───────────────────────────────────────────────────────

  Widget _buildHorizontalIndicator(
    BuildContext context,
    int activeStep,
    Color primaryColor,
  ) {
    final colors = context.colors;
    final spacing = context.spacing;
    final totalSteps = stepTitles.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showStepNumbers)
          Row(
            children: List.generate(totalSteps, (index) {
              final completed = index < activeStep;
              final active = index == activeStep;
              final last = index == totalSteps - 1;

              return Expanded(
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: completed || active
                            ? primaryColor
                            : colors.surface,
                        border: Border.all(
                          color: completed || active
                              ? primaryColor
                              : colors.border,
                          width: active ? 1.8 : 1,
                        ),
                      ),
                      child: Center(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: completed
                              ? Icon(
                                  Icons.check_rounded,
                                  key: const ValueKey('check'),
                                  size: 17,
                                  color: colors.onSecondary,
                                )
                              : Text(
                                  '${index + 1}',
                                  key: ValueKey(index),
                                  style: TextStyle(
                                    color: active
                                        ? colors.onSecondary
                                        : colors.textSecondary,
                                    fontSize: titleSize ?? 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    if (!last)
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: EdgeInsets.symmetric(
                            horizontal: spacing.xs,
                          ),
                          height: 3,
                          decoration: BoxDecoration(
                            color: completed
                                ? primaryColor
                                : colors.border,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }),
          )
        else
          Row(
            children: List.generate(totalSteps, (index) {
              final completed = index <= activeStep;

              return Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeInOut,
                  margin: EdgeInsets.only(
                    right: index == totalSteps - 1 ? 0 : spacing.xs,
                  ),
                  height: 5,
                  decoration: BoxDecoration(
                    color: completed
                        ? primaryColor
                        : colors.border.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              );
            }),
          ),

        // ONBOARDING: el encabezado se puede ocultar.
        if (showHeader) ...[
          SizedBox(height: spacing.md),

          Row(
            children: [
              Text(
                'PASO ${activeStep + 1} DE $totalSteps',
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: context.fontsSize.details,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              if (showProgressPercentage)
                Text(
                  '${(((activeStep + 1) / totalSteps) * 100).round()}%',
                  style: TextStyle(
                    color: primaryColor,
                    fontSize: context.fontsSize.details,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),

          SizedBox(height: spacing.sm),

          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Column(
              key: ValueKey(activeStep),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stepTitles[activeStep],
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: titleSize ?? 22,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                if (activeStep < stepDescriptions.length &&
                    stepDescriptions[activeStep].isNotEmpty) ...[
                  SizedBox(height: spacing.xs),
                  Text(
                    stepDescriptions[activeStep],
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: context.fontsSize.caption,
                      height: 1.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ───────────────────────────────────────────────────────
  // Vertical
  // ───────────────────────────────────────────────────────

  Widget _buildVerticalIndicator(
    BuildContext context,
    int activeStep,
    Color primaryColor,
  ) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...List.generate(stepTitles.length, (index) {
          final completed = index < activeStep;
          final active = index == activeStep;
          final last = index == stepTitles.length - 1;

          final description = index < stepDescriptions.length
              ? stepDescriptions[index]
              : '';

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 34,
                  child: Column(
                    children: [
                      if (showStepNumbers)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          width: 29,
                          height: 29,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: completed || active
                                ? primaryColor
                                : colors.surface,
                            border: Border.all(
                              color: completed || active
                                  ? primaryColor
                                  : colors.border,
                            ),
                          ),
                          child: Center(
                            child: completed
                                ? Icon(
                                    Icons.check_rounded,
                                    color: colors.onSecondary,
                                    size: 16,
                                  )
                                : Text(
                                    '${index + 1}',
                                    style: TextStyle(
                                      color: active
                                          ? colors.onSecondary
                                          : colors.textSecondary,
                                      fontSize: titleSize ?? 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        )
                      else
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          width: 5,
                          height: 29,
                          decoration: BoxDecoration(
                            color: completed || active
                                ? primaryColor
                                : colors.border,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),

                      if (!last)
                        Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 3),
                            color: completed
                                ? primaryColor
                                : colors.border,
                          ),
                        ),
                    ],
                  ),
                ),

                SizedBox(width: spacing.sm),

                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: last ? 0 : spacing.lg,
                      top: 3,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stepTitles[index],
                          style: TextStyle(
                            color: active || completed
                                ? colors.textPrimary
                                : colors.textSecondary,
                            fontSize: titleSize ?? 15,
                            fontWeight: active
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        if (description.isNotEmpty) ...[
                          SizedBox(height: spacing.xs),
                          CustomTextWidget(
                            label: description,
                            
                              color: colors.textSecondary,
                              fontSize: context.fontsSize.caption,
                            
                          
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
