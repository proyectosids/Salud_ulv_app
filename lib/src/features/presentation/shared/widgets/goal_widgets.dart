import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/core/models/exercise_goal.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/goal_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

// UC-208 · WIDGETS DE METAS (archivo nuevo)
//
// Piezas compartidas para mostrar la meta de un ejercicio:
//  • GoalProgressBar: barra con el avance hacia la meta, para la sesión activa.
//  • GoalIncentiveBanner: invitación a establecer una meta propia, para las
//    pantallas de progreso cuando la persona todavía usa la predeterminada.
// Solo usan colores y tamaños del tema.

/// Avance hacia la meta: "Meta: 4000 pasos" y, debajo, la barra con
/// "1200 pasos · 30%". Al llegar a la meta lo celebra.
class GoalProgressBar extends StatelessWidget {
  const GoalProgressBar({
    super.key,
    required this.categoryID,
    required this.amount,
    required this.target,
  });

  final int categoryID;

  /// Avance en la unidad de la meta (pasos o km).
  final double amount;
  final double target;

  double get _fraction {
    if (!amount.isFinite || !target.isFinite || target <= 0) return 0;
    return (amount / target).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final fonts = context.fontsSize;

    final unit = ExerciseGoalRules.unitFor(categoryID);
    final reached = _fraction >= 1;
    final percent = (_fraction * 100).floor();

    // Verde en claro, lima en oscuro: mismo criterio que el anillo de progreso.
    final barColor = reached
        ? colors.success
        : Theme.of(context).brightness == Brightness.dark
        ? colors.tertiary
        : colors.secondary;

    final amountText = unit == GoalUnit.steps
        ? '${amount.round()} pasos'
        : '${amount.toStringAsFixed(2)} km';

    return Semantics(
      label:
          'Meta de ${formatGoalTarget(categoryID, target)}. '
          'Llevas $amountText, $percent por ciento.',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                reached ? Icons.emoji_events_rounded : Icons.flag_rounded,
                size: context.iconSize.sm,
                color: barColor,
              ),
              SizedBox(width: spacing.xs),
              Expanded(
                child: CustomTextWidget(
                  label: reached
                      ? '¡Meta alcanzada! ${formatGoalTarget(categoryID, target)}'
                      : 'Meta: ${formatGoalTarget(categoryID, target)}',
                  // Texto de meta pequeño y sin negrillas: tamaño `details`
                  // del tema (el más chico) y peso normal.
                  fontSize: fonts.details,
                  fontWeight: FontWeight.w400,
                  textAlign: TextAlign.left,
                ),
              ),
              CustomTextWidget(
                label: '$amountText · $percent%',
                fontSize: fonts.details,
                fontWeight: FontWeight.w400,
              ),
            ],
          ),
          SizedBox(height: spacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(spacing.radiusMd),
            child: LinearProgressIndicator(
              value: _fraction,
              minHeight: 8,
              color: barColor,
              // CAMBIO (toques suaves): fondo pastel. Antes era border, que en
              // oscuro es casi blanco y la barra vacía parecía llena.
              backgroundColor: colors.softFill,
            ),
          ),
        ],
      ),
    );
  }
}

/// Texto que invita a establecer una meta propia. Se muestra solo mientras se
/// usa la predeterminada. [onSetGoal] abre donde se establece (Perfil).
class GoalIncentiveBanner extends StatelessWidget {
  const GoalIncentiveBanner({
    super.key,
    required this.categoryID,
    required this.currentTarget,
    required this.onSetGoal,
  });

  final int categoryID;

  /// Meta que se está usando (la predeterminada).
  final double currentTarget;
  final VoidCallback onSetGoal;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final fonts = context.fontsSize;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.secondary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(spacing.radiusLg),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(Icons.flag_rounded, color: colors.secondary),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomTextWidget(
                  label: '¡Ponte una meta de ${goalExerciseName(categoryID)}!',
                  fontSize: fonts.body,
                  fontWeight: FontWeight.w700,
                  textAlign: TextAlign.left,
                ),
                SizedBox(height: spacing.xs),
                CustomTextWidget(
                  label:
                      'Un objetivo propio te ayuda a mantener la constancia. '
                      'Mientras tanto usamos '
                      '${formatGoalTarget(categoryID, currentTarget)}.',
                  fontSize: fonts.caption,
                  textAlign: TextAlign.left,
                ),
                SizedBox(height: spacing.xs),
                TextButton(
                  onPressed: onSetGoal,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: colors.secondary,
                  ),
                  child: const Text('Establecer mi meta'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
