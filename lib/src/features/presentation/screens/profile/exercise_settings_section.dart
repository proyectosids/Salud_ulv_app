// UC-208: sección "Ejercicios" del Perfil (archivo nuevo)
//
// Junta en un solo apartado todo lo del Perfil que se refiere a la actividad
// física: el registro de caminatas manual / automático (UC-202) y las metas de
// cada ejercicio (UC-208).
//
// Metas: una por ejercicio. Al tocar una se abre un cuadro para escribir la
// cantidad; al guardar se confirma con un aviso, y si falla se informa del
// error y la meta queda como estaba. Mientras la persona no ponga una, se usa
// la predeterminada (se indica en el subtítulo).

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/core/models/exercise_goal.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/walk_recording_mode_section.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/goal_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/input_fields.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/popups.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';

class ExerciseSettingsSection extends StatelessWidget {
  const ExerciseSettingsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomTextWidget(
          label: 'Ejercicios',
          fontSize: context.fontsSize.title,
          textAlign: TextAlign.left,
        ),
        SizedBox(height: context.spacing.sm),

        // UC-202: registro manual / automático de caminatas.
        const WalkRecordingModeSection(showTitle: false),
        SizedBox(height: context.spacing.sm),

        // UC-208: metas de cada ejercicio.
        const _ExerciseGoalsList(),
      ],
    );
  }
}

class _ExerciseGoalsList extends StatelessWidget {
  const _ExerciseGoalsList();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ExerciseGoalsBloc, ExerciseGoalsState>(
      listener: (context, state) {
        switch (state) {
          case ExerciseGoalSaved():
            CustomSnackBar.showSuccess(
              context,
              '${goalTitle(state.categoryID)} guardada: '
              '${formatGoalTarget(state.categoryID, state.goals.targetFor(state.categoryID))}',
            );
          case ExerciseGoalFailed():
            CustomSnackBar.showError(context, state.message);
          default:
            break;
        }
      },
      builder: (context, state) {
        final saving = state is ExerciseGoalSaving;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final categoryID in ExerciseGoalRules.categories)
              _GoalTile(
                categoryID: categoryID,
                goals: state.goals,
                enabled: !saving,
              ),
          ],
        );
      },
    );
  }
}

class _GoalTile extends StatelessWidget {
  const _GoalTile({
    required this.categoryID,
    required this.goals,
    required this.enabled,
  });

  final int categoryID;
  final ExerciseGoals goals;
  final bool enabled;

  IconData get _icon => switch (categoryID) {
    ExerciseCategoryIds.walk => Icons.directions_walk_rounded,
    ExerciseCategoryIds.running => Icons.directions_run_rounded,
    _ => Icons.directions_bike_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final target = goals.targetFor(categoryID);
    final text = formatGoalTarget(categoryID, target);
    final subtitle = goals.isCustom(categoryID) ? text : '$text · Predeterminada';

    return Semantics(
      button: true,
      label: '${goalTitle(categoryID)}: $subtitle',
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        enabled: enabled,
        leading: Icon(_icon, color: context.colors.secondary),
        title: Text(goalTitle(categoryID)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.edit_rounded),
        onTap: () => _openDialog(context, target),
      ),
    );
  }

  void _openDialog(BuildContext context, double current) {
    // El bloc se toma aquí: el cuadro se dibuja en otra ruta.
    final bloc = context.read<ExerciseGoalsBloc>();

    CustomDialog.show(
      context,
      title: goalTitle(categoryID),
      icon: _icon,
      // El cuadro trae sus propios botones para poder validar antes de cerrar
      // (los de CustomDialog cierran siempre).
      showActions: false,
      showCloseButton: true,
      child: _GoalForm(
        categoryID: categoryID,
        initialTarget: current,
        onSave: (target) => bloc.add(
          SetExerciseGoalEvent(categoryID: categoryID, target: target),
        ),
      ),
    );
  }
}

class _GoalForm extends StatefulWidget {
  const _GoalForm({
    required this.categoryID,
    required this.initialTarget,
    required this.onSave,
  });

  final int categoryID;
  final double initialTarget;
  final void Function(double target) onSave;

  @override
  State<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<_GoalForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller = TextEditingController(
    text: formatGoalAmount(widget.initialTarget),
  );

  GoalUnit get _unit => ExerciseGoalRules.unitFor(widget.categoryID);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Acepta coma o punto decimal.
  double? _parse(String? text) =>
      double.tryParse((text ?? '').trim().replaceAll(',', '.'));

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final target = _parse(_controller.text)!;

    Navigator.pop(context);
    widget.onSave(target);
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final colors = context.colors;
    final defaultText = formatGoalTarget(
      widget.categoryID,
      ExerciseGoalRules.defaultTargetFor(widget.categoryID),
    );

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CustomTextWidget(
            label:
                'Cantidad que quieres alcanzar en cada actividad de '
                '${goalExerciseName(widget.categoryID)}.',
            fontSize: context.fontsSize.caption,
          ),
          SizedBox(height: spacing.md),
          CustomTextFormField(
            label: _unit == GoalUnit.steps ? 'Meta (pasos)' : 'Meta (km)',
            hintText: 'Predeterminada: $defaultText',
            controller: _controller,
            keyboardType: TextInputType.numberWithOptions(
              decimal: _unit == GoalUnit.kilometers,
            ),
            validator: (value) =>
                ExerciseGoalRules.validate(widget.categoryID, _parse(value)),
          ),
          SizedBox(height: spacing.lg),
          Row(
            children: [
              Expanded(
                child: SimpleButton(
                  label: 'Cancelar',
                  fullWidth: true,
                  showShadow: false,
                  color: colors.surface,
                  borderColor: colors.border,
                  textColor: colors.textSecondary,
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: SimpleButton(
                  label: 'Guardar',
                  fullWidth: true,
                  onPressed: _submit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
