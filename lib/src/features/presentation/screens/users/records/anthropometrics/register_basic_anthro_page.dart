import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/save_usecase.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/anthro_repo.dart';

import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_state.dart';

import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/anthro_records_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';

import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/containers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/ruler_picker.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/stepper.dart';
// CAMBIO (toques suaves de color).
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/soft_accents.dart';

// ─────────────────────────────────────────────────────────
// RegisterBasicAnthroPage
// ─────────────────────────────────────────────────────────

class RegisterBasicAnthroPage extends StatelessWidget {
  const RegisterBasicAnthroPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SaveBasicAnthroBloc(
        saveAnthroUsecase: SaveAnthroUsecase(
          AnthroLocalStorage(),
          CurrentUserSession(),
        ),
      ),
      child: const _RegisterBasicAnthroPage(),
    );
  }
}

// ─────────────────────────────────────────────────────────
// Page State
// ─────────────────────────────────────────────────────────

class _RegisterBasicAnthroPage extends StatefulWidget {
  const _RegisterBasicAnthroPage();

  @override
  State<_RegisterBasicAnthroPage> createState() =>
      _RegisterBasicAnthroPageState();
}

class _RegisterBasicAnthroPageState extends State<_RegisterBasicAnthroPage> {
  // ───────────────────────────────────────────────────────
  // Stepper
  // ───────────────────────────────────────────────────────

  int currentStep = 0;

  final List<String> stepTitles = ['Altura', 'Peso', 'IMC'];

  final List<String> stepDescriptions = [
    'Indica cuánto mides actualmente.',
    'Registra tu peso corporal actual.',
    // CAMBIO (IMC): texto acorde al selector automático/manual.
    'Elige cómo registrar tu índice de masa corporal.',
  ];

  // CAMBIO (IMC): modo de registro del IMC. Automático por defecto.
  bool _autoBmi = true;

  double get _calculatedBmi => calculateBmi(
    weightKg: _weightController.value,
    heightCm: _heightController.value,
  );

  // ───────────────────────────────────────────────────────
  // Anthropometric values
  // ───────────────────────────────────────────────────────

  final _heightController = RulerPickerController(
    min: basicAnthroRanges['Altura']!.min.toDouble(),
    max: basicAnthroRanges['Altura']!.max.toDouble(),
    initialValue: 170,
  );
  final _weightController = RulerPickerController(
    min: basicAnthroRanges['Peso']!.min.toDouble(),
    max: basicAnthroRanges['Peso']!.max.toDouble(),
    initialValue: 70,
  );
  final _bmiController = RulerPickerController(
    min: basicAnthroRanges['IMC']!.min.toDouble(),
    max: basicAnthroRanges['IMC']!.max.toDouble(),
    initialValue: 22,
  );

  // ───────────────────────────────────────────────────────
  // Navigation
  // ───────────────────────────────────────────────────────

  void _nextStep(BuildContext context) {
    if (currentStep == stepTitles.length - 1) {
      _onSubmit(context);
      return;
    }

    setState(() {
      currentStep++;
    });
  }

  void _previousStep() {
    if (currentStep <= 0) return;

    setState(() {
      currentStep--;
    });
  }

  // ───────────────────────────────────────────────────────
  // Submit
  // ───────────────────────────────────────────────────────

  void _onSubmit(BuildContext context) {
    context.read<SaveBasicAnthroBloc>().add(
      SaveAnthroEvent(
        Anthropometrics(
          height: _heightController.value.toDouble(),
          weight: _weightController.value.toDouble(),
          // CAMBIO (IMC): valor calculado o ingresado, según el modo.
          bmi: _autoBmi ? _calculatedBmi : _bmiController.value.toDouble(),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _heightController.dispose();
    _weightController.dispose();
    _bmiController.dispose();
    super.dispose();
  }

  // ───────────────────────────────────────────────────────
  // Step content
  // ───────────────────────────────────────────────────────

  Widget _buildStepContent(BuildContext context) {
    switch (currentStep) {
      case 0:
        return NumericRulerPicker(
          controller: _heightController,
          suffix: ' cm',
          height: 100,
        );

      case 1:
        return NumericRulerPicker(
          controller: _weightController,
          suffix: ' kg',
          height: 100,
          step: 0.1,
        );

      case 2:
        return _buildBmiStep(context);

      default:
        return const SizedBox.shrink();
    }
  }

  // CAMBIO (IMC): paso 3 con selector entre cálculo automático e ingreso
  // manual. La regla deslizante del modo manual es la misma que ya existía.
  Widget _buildBmiStep(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: true,
              label: Text('Automático'),
              icon: Icon(Icons.calculate_outlined),
            ),
            ButtonSegment(
              value: false,
              label: Text('Manual'),
              icon: Icon(Icons.edit_outlined),
            ),
          ],
          selected: {_autoBmi},
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            backgroundColor: colors.surface,
            foregroundColor: colors.textPrimary,
            selectedBackgroundColor: colors.tertiary,
            // Texto claro sobre el color seleccionado en ambos temas
            // CAMBIO (paletas de color): o el que se lea, si el color es claro.
            selectedForegroundColor: colors.readableOn(
              colors.tertiary,
              preferred: isDark ? colors.textPrimary : colors.textAlt,
            ),
          ),
          onSelectionChanged: (selection) {
            setState(() {
              _autoBmi = selection.first;
            });
          },
        ),

        SizedBox(height: spacing.md),

        if (_autoBmi)
          _buildCalculatedBmi(context)
        else
          NumericRulerPicker(
            controller: _bmiController,
            suffix: ' kg/m2',
            height: 100,
            step: 0.1,
            // isCircular: true,
          ),
      ],
    );
  }

  Widget _buildCalculatedBmi(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    final bmi = _calculatedBmi;
    final weight = _weightController.value.toStringAsFixed(1);
    final heightM = (_heightController.value / 100).toStringAsFixed(2);
    final range = basicAnthroRanges['IMC']!;

    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(spacing.radiusMd),
      ),
      child: Column(
        children: [
          CustomTextWidget(
            label: '${bmi.toStringAsFixed(1)} kg/m2',
            fontSize: context.fontsSize.headline,
            color: colors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
          SizedBox(height: spacing.xs),
          CustomTextWidget(
            label: 'Calculado: $weight kg ÷ ($heightM m)²',
            fontSize: context.fontsSize.caption,
            color: colors.textSecondary,
          ),
          if (!isBmiInRange(bmi)) ...[
            SizedBox(height: spacing.sm),
            CustomTextWidget(
              label:
                  'El IMC está fuera del rango permitido '
                  '(${range.min} a ${range.max}). Revisa tu altura y peso.',
              fontSize: context.fontsSize.caption,
              color: colors.danger,
            ),
          ],
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────
  // Build
  // ───────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Scaffold(
      backgroundColor: context.colors.background,

      appBar: AppBar(
        // backgroundColor: colors.background,
        elevation: 0,
        // CAMBIO (toques suaves): línea de color bajo el título.
        shape: softAppBarLine(context),
        title: CustomTextWidget(
          label: 'Registro de antropometría',
          fontSize: context.fontsSize.headline,
          fontWeight: FontWeight.w700,
          // textAlign: TextAlign.left,
        ),
      ),

      body: SafeArea(
        top: true,
        bottom: true,

        child: BlocListener<SaveBasicAnthroBloc, AnthroState>(
          listener: (context, state) {
            if (state is AnthroSaved) {
              CustomSnackBar.showSuccess(context, 'Registro guardado');

              Navigator.pop(
                context,
                MaterialPageRoute(builder: (context) => AnthroRecordsPage()),
              );
            }

            if (state is AnthroError) {
              CustomSnackBar.showError(context, state.message);
            }
          },

          child: BlocBuilder<SaveBasicAnthroBloc, AnthroState>(
            builder: (context, state) {
              final isLoading = false;

              return Padding(
                padding: EdgeInsets.all(context.spacing.md),
                child: SingleChildScrollView(
                  child: CustomStepper(

                    title: CustomTextWidget(
                      label:
                          'Ingresa tus datos corporales básicos para su evaluación',
                      fontSize: context.fontsSize.body,
                      color: colors.textSecondary,
                      textAlign: TextAlign.left,
                    ),
                    // description: [
                    //   // SizedBox(height: spacing.lg),
                    //   // CustomTextWidget(
                    //   //   label:
                    //   //       'Ingresa tus datos corporales básicos para su evaluación',
                    //   //   fontSize: context.fontsSize.body,
                    //   //   color: colors.textSecondary,
                    //   //   textAlign: TextAlign.left,
                    //   // ),

                    //   SizedBox(height: spacing.md),

                    //   // CustomTextWidget(
                    //   //   label:
                    //   //       'Si no conoces tus medidas, acércate a '
                    //   //       'estos departamentos para realizar tu '
                    //   //       'medición corporal.',
                    //   //   fontSize: context.fontsSize.body,
                    //   //   color: colors.textSecondary,
                    //   //   textAlign: TextAlign.left,
                    //   // ),
                    //   // SizedBox(height: spacing.md),
                    // ],
                    currentStep: currentStep,
                    showProgressPercentage: true,
                    // expand: true,

                    stepTitles: stepTitles,
                    stepDescriptions: stepDescriptions,

                    stepContent: _buildStepContent(context),

                    onContinue: () => _nextStep(context),
                    onCancel: _previousStep,

                    isLoading: isLoading,

                    continueLabel: currentStep == stepTitles.length - 1
                        ? 'Guardar'
                        : 'Continuar',

                    showStepNumbers: false,

                    orientation: StepperOrientation.horizontal,

                    // mainColor: colors.secondary,
                    // btnTextColor: colors.onSecondary,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
