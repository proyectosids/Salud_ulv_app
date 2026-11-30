// UC-005 · INTERFAZ: agregar datos antropométricos avanzados a un registro.
//
// Pasos: SMM → Masa de grasa → % de grasa → ICC
// Altura, peso e IMC ya existen en el registro y no se vuelven a pedir.

import 'dart:async'; // CAMBIO (envío): unawaited

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:salud_ulv_app/src/core/data/DTOs/anthro_dto.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/save_usecase.dart';

import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_state.dart';

import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/ruler_picker.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/stepper.dart';
// CAMBIO (toques suaves de color).
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/soft_accents.dart';
import 'package:salud_ulv_app/src/features/services/anthro_sync_service.dart'; // CAMBIO (envío)

class AddAdvancedAnthroPage extends StatelessWidget {
  /// Registro existente al que se le agregarán los datos.
  final Anthropometrics record;

  const AddAdvancedAnthroPage({
    super.key,
    required this.record,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SaveAdvancedAnthroBloc(
        saveAnthroUsecase: SaveAnthroUsecase(
          AnthroLocalStorage(),
          CurrentUserSession(),
        ),
        // CAMBIO (envío): al guardar los datos avanzados se envían a la API.
        onSaved: () => unawaited(syncAnthroNow()),
      ),
      child: _AddAdvancedAnthroPage(
        record: record,
      ),
    );
  }
}

class _AddAdvancedAnthroPage extends StatefulWidget {
  final Anthropometrics record;

  const _AddAdvancedAnthroPage({
    required this.record,
  });

  @override
  State<_AddAdvancedAnthroPage> createState() =>
      _AddAdvancedAnthroPageState();
}

class _AddAdvancedAnthroPageState
    extends State<_AddAdvancedAnthroPage> {
  // ── Stepper ──────────────────────────────────────────────

  int currentStep = 0;

  final List<String> stepTitles = [
    'Músculo',
    'Grasa',
    '% Grasa',
    'ICC',
  ];

  final List<String> stepDescriptions = [
    'Ingresa tu masa músculo esquelética.',
    'Ingresa tu masa de grasa.',
    'Ingresa tu porcentaje de grasa corporal.',
    'Ingresa tu índice cintura-cadera.',
  ];

  // ── Valores ──────────────────────────────────────────────

  final _smmController = RulerPickerController(
    min: advancedAnthroRanges['SMM']!.min.toDouble(),
    max: advancedAnthroRanges['SMM']!.max.toDouble(),
    initialValue: 25,
  );

  final _fatMassController = RulerPickerController(
    min: advancedAnthroRanges['MasaGrasa']!.min.toDouble(),
    max: advancedAnthroRanges['MasaGrasa']!.max.toDouble(),
    initialValue: 7,
  );

  final _bodyFatPercentController = RulerPickerController(
    min: advancedAnthroRanges['PorcentajeGrasa']!.min.toDouble(),
    max: advancedAnthroRanges['PorcentajeGrasa']!.max.toDouble(),
    initialValue: 22,
  );

  final _whrController = RulerPickerController(
    min: advancedAnthroRanges['ICC']!.min.toDouble(),
    max: advancedAnthroRanges['ICC']!.max.toDouble(),
    initialValue: 1,
  );

  @override
  void dispose() {
    _smmController.dispose();
    _fatMassController.dispose();
    _bodyFatPercentController.dispose();
    _whrController.dispose();

    super.dispose();
  }

  // ── Navegación ───────────────────────────────────────────

  void _nextStep(BuildContext context) {
    if (currentStep == stepTitles.length - 1) {
      _confirmAndSubmit(context);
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

  // ── Confirmación y envío ─────────────────────────────────

  Future<void> _confirmAndSubmit(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Guardar datos?'),
        content: const Text(
          'Solo puedes agregar estos datos una vez a este registro. '
          'Revisa que sean correctos antes de guardar.',
        ),
        actions: [
          // CAMBIO: el color por defecto (primary) casi no se lee.
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.textPrimary),
            child: const Text('Revisar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.textPrimary),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    _onSubmit(context);
  }

  void _onSubmit(BuildContext context) {
    final id = widget.record.anthropometricID;

    debugPrint('ID del registro a actualizar: $id');

    if (id == null) {
      CustomSnackBar.showError(
        context,
        'No se pudo identificar el registro',
      );
      return;
    }

    // DTO → dominio.
    // El anthropometricID indica qué registro se actualiza.
    final data = AnthropometricsDTO(
      smm: _smmController.value.toDouble(),
      fatMass: _fatMassController.value.toDouble(),
      bodyFatPercentage: _bodyFatPercentController.value.toDouble(),
      whr: _whrController.value.toDouble(),
    ).toDomain()
      ..anthropometricID = id;

    context.read<SaveAdvancedAnthroBloc>().add(
          SaveAnthroEvent(data),
        );
  }

  // ── Contenido de cada paso ───────────────────────────────

  Widget _buildStepContent() {
    switch (currentStep) {
      case 0:
        return NumericRulerPicker(
          controller: _smmController,
          suffix: ' kg',
          height: 100,
          step: 0.1,
        );

      case 1:
        return NumericRulerPicker(
          controller: _fatMassController,
          suffix: ' kg',
          height: 100,
          step: 0.1,
        );

      case 2:
        return NumericRulerPicker(
          controller: _bodyFatPercentController,
          suffix: ' %',
          height: 100,
          step: 0.1,
        );

      case 3:
        return NumericRulerPicker(
          controller: _whrController,
          suffix: '',
          height: 100,
          step: 0.01,
        );

      default:
        return const SizedBox.shrink();
    }
  }

  // ── Interfaz ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final date = widget.record.registeredAt;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        elevation: 0,
        // CAMBIO (toques suaves): línea de color bajo el título.
        shape: softAppBarLine(context),
        title: CustomTextWidget(
          label: 'Más datos antropométricos',
          fontSize: context.fontsSize.headline,
          fontWeight: FontWeight.w700,
        ),
      ),
      body: SafeArea(
        child: BlocListener<SaveAdvancedAnthroBloc, AnthroState>(
          listener: (context, state) {
            if (state is AnthroSaved) {
              CustomSnackBar.showSuccess(
                context,
                'Registro guardado',
              );

              // Regresa a la pantalla anterior e informa que hubo cambios.
              // AnthroRecordsPage recibirá este resultado y actualizará
              // sus dos BLoC.
              Navigator.pop(context, true);
            }

            if (state is AnthroError) {
              CustomSnackBar.showError(
                context,
                state.message,
              );
            }
          },
          child: BlocBuilder<SaveAdvancedAnthroBloc, AnthroState>(
            builder: (context, state) {
              return Padding(
                padding: EdgeInsets.all(context.spacing.md),
                child: SingleChildScrollView(
                  child: CustomStepper(
                    title: CustomTextWidget(
                      label: date == null
                          ? 'Agrega los demás datos de tu registro'
                          : 'Agrega los demás datos de tu registro del '
                              '${formatDateWithWord(date)}',
                      fontSize: context.fontsSize.body,
                      color: colors.textSecondary,
                      textAlign: TextAlign.left,
                    ),
                    currentStep: currentStep,
                    showProgressPercentage: true,
                    stepTitles: stepTitles,
                    stepDescriptions: stepDescriptions,
                    stepContent: _buildStepContent(),
                    onContinue: () => _nextStep(context),
                    onCancel: _previousStep,
                    isLoading: state is AnthroLoading,
                    continueLabel:
                        currentStep == stepTitles.length - 1
                            ? 'Guardar'
                            : 'Continuar',
                    showStepNumbers: false,
                    orientation: StepperOrientation.horizontal,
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