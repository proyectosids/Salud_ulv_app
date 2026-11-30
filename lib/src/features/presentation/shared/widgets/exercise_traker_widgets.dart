// ─────────────────────────────────────────────────────────
// Modelo para stats dinámicos
// ─────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart'; // UC-208
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_state.dart'; // UC-208
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/goal_formatters.dart'; // UC-208
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/glass_surface.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/goal_widgets.dart'; // UC-208
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';

class ExerciseStat {
  final IconData icon;
  final String label;
  final String value;

  const ExerciseStat({
    required this.icon,
    required this.label,
    required this.value,
  });
}

// ─────────────────────────────────────────────────────────
// _StatCard
// ─────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final IconData? icon;
  final String label;
  final String value;

  const _StatCard({required this.label, required this.value, this.icon});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      width: 125,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.secondary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(context.spacing.radiusLg),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Solo se muestra el círculo del icono si icon no es null.
          if (icon != null) ...[
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colors.surface.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: colors.secondary),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: context.fontsSize.caption,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: context.fontsSize.caption - 2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// Tarjeta de info: recibe TODO por parámetro, sin BlocBuilder
// ─────────────────────────────────────────────────────────

Widget exerciseInfoCard(
  BuildContext context, {
  required String title,
  required IconData icon,
  required String
  statusLabel, // 'Pausado' / 'En progreso' / 'Listo para comenzar'
  required bool isTracking, // controla el puntito verde
  required String time, // ya formateado, ej '02:15'
  required List<ExerciseStat> stats,
}) {
  final colors = context.colors;

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    decoration: BoxDecoration(
      color: colors.surface.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(24),
      boxShadow: context.shadows.md(),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: colors.secondary, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    statusLabel,
                    style: TextStyle(color: colors.textPrimary, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (isTracking)
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: colors.success,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: colors.success.withValues(alpha: 0.35),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
          ],
        ),

        const SizedBox(height: 12),

        Text(
          time,
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
            color: colors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),

        if (stats.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (final stat in stats)
                _StatCard(
                  icon: stat.icon,
                  label: stat.label,
                  value: stat.value,
                ),
            ],
          ),
        ],
      ],
    ),
  );
}

// ─────────────────────────────────────────────────────────
// Controles: también reciben el "modo" por parámetro
// ─────────────────────────────────────────────────────────

enum ExerciseControlsMode { initial, tracking, paused }

Widget exerciseControls(
  BuildContext context, {
  required ExerciseControlsMode mode,
  required VoidCallback onStart,
  required VoidCallback onPause,
  required VoidCallback onResume,
  required VoidCallback onDiscard,
  required VoidCallback onSave,
}) {
  return Container(
    padding: EdgeInsets.symmetric(vertical: context.spacing.md),
    decoration: BoxDecoration(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(28),
      // boxShadow: context.shadows.boxShadow,
    ),
    child: switch (mode) {
      ExerciseControlsMode.initial => Center(
        // child: circleButton(
        //   icon: Icons.play_arrow_rounded,
        //   background: colors.onPrimary,
        //   foreground: colors.onSecondary,
        //   onPressed: onStart,
        //   // size: 80
        // ),
        child: TrackActionButton(
          onPressed: onStart,
          icon: Icons.play_arrow_rounded,
          width: 150,
        ),
      ),
      ExerciseControlsMode.tracking => Center(
        // child: circleButton(
        //   icon: Icons.pause_rounded,
        //   background: colors.onPrimary,
        //   foreground: colors.onSecondary,
        //   onPressed: onPause,
        //   size: 90,
        // ),
        child: TrackActionButton(
          icon: Icons.pause_rounded,
          onPressed: onPause,
          width: 150,
        ),
      ),
      ExerciseControlsMode.paused => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // GestureDetector(
          //   onLongPress: onDiscard,
          //   child: circleButton(
          //     icon: Icons.delete_rounded,
          //     background: colors.danger,
          //     foreground: colors.background,
          //     size: 55,
          //     iconSize: context.iconSize.md,
          //     onPressed: () {},
          //   ),
          // ),
          // // SlideToConfirm(icon: Icons.delete_rounded, onConfirmed: onDiscard),

          // SizedBox(width: context.spacing.md),
          // circleButton(
          //   icon: Icons.play_arrow_rounded,
          //   background: colors.onPrimary,
          //   foreground: colors.onSecondary,
          //   onPressed: onResume,
          // ),
          // SizedBox(width: context.spacing.md),
          // circleButton(
          //   icon: Icons.check_rounded,
          //   background: colors.success,
          //   foreground: colors.background,
          //   size: 55,
          //   iconSize: context.iconSize.md,
          //   onPressed: onSave,
          // ),
          TrackActionButton(
            onPressed: onResume,
            icon: Icons.play_arrow_rounded,
            width: 150,
          ),
          SizedBox(height: context.spacing.md),

          Row(
            mainAxisAlignment: .center,
            mainAxisSize: .max,
            crossAxisAlignment: .center,
            children: [
              SlideToConfirm(onConfirmed: onDiscard, width: 100),
              SizedBox(width: context.spacing.sm),
              TrackActionButton(
                onPressed: onSave,
                icon: Icons.save,
                width: 100,
              ),
            ],
          ),
        ],
      ),
    },
  );
}

class TrackActionButton extends StatelessWidget {
  const TrackActionButton({
    super.key,
    this.label,
    required this.onPressed,
    this.icon,
    this.color,
    this.foregroundColor,
    this.height = 56,
    this.width = 100,
  });

  final String? label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;
  final Color? foregroundColor;
  final double height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final bg = color ?? colors.secondary;
    // CAMBIO (paletas de color): sobre el secondary de algunas paletas
    // textPrimary no se lee.
    final fg =
        foregroundColor ??
        (color == null
            ? colors.readableOn(
                bg,
                preferred: colors.textPrimary,
                minContrast: 4.5,
              )
            : colors.textPrimary);

    return SizedBox(
      width: width ?? double.infinity,
      height: height,
      child: Material(
        color: onPressed == null ? bg.withValues(alpha: 0.4) : bg,
        borderRadius: BorderRadius.circular(height / 2),
        elevation: 2,
        child: InkWell(
          borderRadius: BorderRadius.circular(height / 2),
          onTap: onPressed,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: .center,
            children: [
              if (icon != null) ...[
                Icon(icon, color: fg, size: context.iconSize.lg),
                // const SizedBox(width: 8),
              ],
              Flexible(
                child: CustomTextWidget(
                  label: label ?? '',
                  color: fg,
                  fontSize: context.fontsSize.details,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({
    super.key,
    this.label,
    required this.onConfirmed,
    this.icon = Icons.close_rounded,
    this.color,
    this.height = 50,
    this.threshold = 0.85, // how far to slide (0-1) to count as confirmed
    this.width,
  });

  final String? label;
  final VoidCallback onConfirmed;
  final IconData icon;
  final Color? color;
  final double height;
  final double threshold;
  final double? width;

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm> {
  double _dx = 0;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = widget.color ?? colors.warning;
    final width = widget.width ?? double.infinity;

    return LayoutBuilder(
      builder: (context, constraints) {
        const pad = 4.0;
        final thumb = widget.height - pad * 2;
        final maxDx = (constraints.maxWidth - thumb - pad * 2).clamp(
          1.0,
          width,
        );
        final progress = (_dx / maxDx).clamp(0.0, 1.0);

        void onEnd() {
          if (progress >= widget.threshold) {
            HapticFeedback.mediumImpact();
            setState(() {
              _dragging = false;
              _dx = maxDx;
            });
            widget.onConfirmed();
            // Reset in case the widget stays on screen
            Future.delayed(const Duration(milliseconds: 400), () {
              if (mounted) setState(() => _dx = 0);
            });
          } else {
            setState(() {
              _dragging = false;
              _dx = 0; // snap back
            });
          }
        }

        return Container(
          height: widget.height,
          width: widget.width ?? double.infinity,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(widget.height / 2),
            border: Border.all(color: colors.danger),
          ),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              // Fill that follows the thumb
              AnimatedContainer(
                duration: _dragging
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                width: _dx + thumb + pad * 2,
                decoration: BoxDecoration(
                  color: colors.danger.withAlpha(200),
                  borderRadius: BorderRadius.circular(widget.height / 2),
                ),
              ),

              // Label fades as you slide
              Center(
                child: Opacity(
                  opacity: 1 - progress,
                  child: Padding(
                    padding: EdgeInsets.only(left: thumb),
                    child: Text(
                      widget.label ?? '',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),

              // Thumb
              AnimatedPositioned(
                duration: _dragging
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                left: pad + _dx,
                child: GestureDetector(
                  onHorizontalDragStart: (_) =>
                      setState(() => _dragging = true),
                  onHorizontalDragUpdate: (d) => setState(
                    () => _dx = (_dx + d.delta.dx).clamp(0.0, maxDx),
                  ),
                  onHorizontalDragEnd: (_) => onEnd(),
                  onHorizontalDragCancel: onEnd,
                  child: Container(
                    width: thumb,
                    height: thumb,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(widget.icon, color: colors.warning),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class ExerciseTypeSelector extends StatelessWidget {
  const ExerciseTypeSelector({
    super.key,
    required this.selected,
    required this.onSelected,
    this.enabled = true,
  });

  final ExerciseType selected;
  final ValueChanged<ExerciseType> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Container(
        padding: EdgeInsets.all(context.spacing.xs),
        decoration: BoxDecoration(
          color: colors.secondary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(context.spacing.radiusLg),
        ),
        child: Row(
          children: [
            for (final type in ExerciseType.values)
              Expanded(
                child: _TypeItem(
                  type: type,
                  isSelected: type == selected,
                  onTap: enabled ? () => onSelected(type) : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TypeItem extends StatelessWidget {
  const _TypeItem({
    required this.type,
    required this.isSelected,
    required this.onTap,
  });

  final ExerciseType type;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // CAMBIO (paletas de color): antes onSecondary sobre secondary, casi
    // ilegible.
    final selectedForeground = colors.readableOn(
      colors.secondary,
      preferred: colors.textAlt,
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? colors.secondary : Colors.transparent,
          borderRadius: BorderRadius.circular(context.spacing.radiusLg),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              type.icon,
              size: context.iconSize.md,
              color: isSelected ? selectedForeground : colors.textPrimary,
            ),
            const SizedBox(height: 4),
            Text(
              type.label,
              style: TextStyle(
                fontSize: context.fontsSize.details,
                fontWeight: FontWeight.w600,
                color: isSelected ? selectedForeground : colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// Pantalla de tracking · tarjetas translúcidas sobre el mapa
//
// CAMBIO: la hoja plegable (TrackingSheetContent) se reemplazó por
//  • TrackingMetricsCard: tarjeta superior con estado, cronómetro, métricas del
//    ejercicio, meta (UC-208) y aviso de pausa automática (UC-202).
//  • TrackingControlPanel: panel inferior con el botón central (iniciar /
//    pausar / reanudar) y, solo en pausa, descartar (izquierda) y guardar
//    (derecha).
//  • TrackingBottomControls: el selector Caminata / Running / Ciclismo (solo
//    sin actividad) y el panel.
// Las métricas de cada ejercicio, su formato y la meta son EXACTAMENTE las que
// mostraba la hoja; solo cambió dónde y cómo se dibujan (la caminata ahora
// pone los pasos primero, como en el diseño).
// ─────────────────────────────────────────────────────────

// ───────── Formateadores ─────────

String _formatSpeedKmh(double? speedMs) {
  if (speedMs == null || !speedMs.isFinite || speedMs < 0) return '--';
  return (speedMs * 3.6).toStringAsFixed(1);
}

/// Ritmo en min/km a partir de la velocidad en m/s. "--:--" si casi no hay movimiento.
String _formatPace(double? speedMs) {
  if (speedMs == null || !speedMs.isFinite || speedMs < 0.5) return '--:--';
  final secPerKm = 1000 / speedMs;
  var minutes = secPerKm ~/ 60;
  var seconds = (secPerKm % 60).round();
  if (seconds == 60) {
    minutes += 1;
    seconds = 0;
  }
  // Ritmos absurdos (> 60 min/km) se consideran sin movimiento.
  if (minutes >= 60) return '--:--';
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

/// UC-208: avance hacia la meta en la unidad de la meta del ejercicio: pasos
/// para caminatas y kilómetros para running y ciclismo. 0 si no hay actividad.
double _goalAmountFor(ExerciseTrackingState state) {
  final active = state is ActiveExerciseState ? state : null;

  return switch (state.selectedType) {
    ExerciseType.walk => (active?.steps ?? 0).toDouble(),
    ExerciseType.running ||
    ExerciseType.cycling => (active?.distance ?? 0) / 1000,
  };
}

/// Estadísticas según el tipo de actividad (las mismas de siempre):
///  • Caminata: pasos, distancia, calorías y cadencia.
///  • Running: distancia, ritmo, calorías y cadencia.
///  • Ciclismo: distancia, velocidad y calorías (sin sensor de cadencia).
List<_TileData> _statsFor(ExerciseTrackingState state) {
  final active = state is ActiveExerciseState ? state : null;

  final hasDistance = active?.distance != null && active!.distance! > 0;
  final distance = hasDistance
      ? (active.distance! / 1000).toStringAsFixed(2)
      : '--';

  final distanceTile = _TileData(
    label: 'Distancia',
    data: distance,
    sufix: hasDistance ? 'km' : '',
  );

  // UC-203: calorías para todas las actividades; cadencia solo si cuentan
  // pasos (caminata y running; ciclismo no tiene sensor para medirla).
  final caloriesTile = _TileData(
    label: 'Calorías',
    data: active?.caloriesBurned != null
        ? active!.caloriesBurned!.round().toString()
        : '--',
    sufix: active?.caloriesBurned != null ? 'kcal' : '',
  );

  final cadenceTile = _TileData(
    label: 'Cadencia',
    data: active?.cadence != null ? active!.cadence!.round().toString() : '--',
    // 'ppm' = pasos por minuto; abreviado para que quepa junto al valor
    // (la etiqueta "Cadencia" da el contexto).
    sufix: active?.cadence != null ? 'ppm' : '',
  );

  switch (state.selectedType) {
    case ExerciseType.walk:
      return [
        _TileData(
          label: 'Pasos',
          data: active?.steps != null ? '${active!.steps}' : '--',
        ),
        distanceTile,
        caloriesTile,
        cadenceTile,
      ];

    case ExerciseType.running:
      final pace = _formatPace(active?.speed);
      return [
        distanceTile,
        _TileData(
          label: 'Ritmo',
          data: pace,
          sufix: pace == '--:--' ? '' : 'min/km',
        ),
        caloriesTile,
        cadenceTile,
      ];

    case ExerciseType.cycling:
      final speed = _formatSpeedKmh(active?.speed);
      return [
        distanceTile,
        _TileData(
          label: 'Velocidad',
          data: speed,
          sufix: speed == '--' ? '' : 'km/h',
        ),
        caloriesTile,
      ];
  }
}

// ───────── Tarjeta superior ─────────

/// Tarjeta superior: cronómetro y métricas del ejercicio elegido, con el avance
/// hacia la meta (UC-208). Lee el bloc de seguimiento por sí sola. No dice qué
/// ejercicio ni qué estado es: eso lo muestra el menú de ejercicio y el botón
/// central del panel.
class TrackingMetricsCard extends StatelessWidget {
  const TrackingMetricsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final colors = context.colors;
    final fonts = context.fontsSize;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BlocBuilder<ExerciseTrackingBloc, ExerciseTrackingState>(
      builder: (context, state) {
        final hasData = state is ActiveExerciseState;

        final time = hasData ? formatDuration(state.timeElapsed) : '--:--';

        // UC-202: la pausa automática (falta de movimiento) se distingue de la
        // que hace la persona: se reanuda sola.
        final autoPaused = state is ExercisePaused && state.pausedForInactivity;

        // El azul del tema claro es el del diseño; el del tema oscuro es casi
        // negro, así que ahí el cronómetro usa el color de texto.
        final timerColor = isDark ? colors.textPrimary : colors.tertiary;

        final stats = _statsFor(state);

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlassSurface(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.sm + spacing.xs,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    time,
                    style: TextStyle(
                      color: timerColor,
                      fontSize: fonts.display + spacing.xs,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      // Dígitos de igual ancho: el cronómetro no "tiembla".
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),

                  SizedBox(height: spacing.sm),

                  // Métricas en una sola fila (3 o 4 según el ejercicio).
                  Row(
                    children: [
                      for (final stat in stats)
                        Expanded(child: _MetricItem(stat: stat)),
                    ],
                  ),

                  // UC-208: meta del ejercicio y avance de la sesión activa.
                  SizedBox(height: spacing.sm + spacing.xs),
                  BlocBuilder<ExerciseGoalsBloc, ExerciseGoalsState>(
                    builder: (context, goalsState) {
                      final categoryID = state.selectedType.categoryID;
                      return GoalProgressBar(
                        categoryID: categoryID,
                        amount: _goalAmountFor(state),
                        target: goalsState.goals.targetFor(categoryID),
                      );
                    },
                  ),
                ],
              ),
            ),

            if (autoPaused) ...[
              SizedBox(height: spacing.sm),
              const GlassSurface(
                radius: 16,
                child: _AutoPauseNotice(), // UC-202
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Una métrica: etiqueta pequeña arriba y el valor (con su unidad) en negrita.
/// El valor se reduce si no cabe en su columna (p. ej. "12:34 min/km").
class _MetricItem extends StatelessWidget {
  const _MetricItem({required this.stat});

  final _TileData stat;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fonts = context.fontsSize;

    final value = stat.sufix.isEmpty ? stat.data : '${stat.data} ${stat.sufix}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // CAMBIO (toques suaves): icono pequeño junto a la etiqueta. Se
        // reduce si no cabe en su columna.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_statIcon(stat.label), size: 13, color: colors.secondary),
              const SizedBox(width: 3),
              Text(
                stat.label,
                maxLines: 1,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: fonts.details,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: fonts.body,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

/// Icono de cada métrica de la tarjeta superior.
IconData _statIcon(String label) => switch (label) {
  // No el de caminata: ya identifica al tipo de ejercicio.
  'Pasos' => Icons.stairs_rounded,
  'Distancia' => Icons.place_outlined,
  'Calorías' => Icons.local_fire_department_outlined,
  'Cadencia' => Icons.graphic_eq_rounded,
  'Ritmo' => Icons.timer_outlined,
  _ => Icons.speed_rounded,
};

// ───────── Panel inferior ─────────

/// Menú plegable del ejercicio (solo sin actividad) y panel de controles. Va
/// abajo de la pantalla, sobre el mapa.
///
/// El botón que abre el menú está en el panel, a la izquierda del de iniciar.
/// Al tocarlo, las tres opciones se despliegan hacia arriba, sobre el panel;
/// al elegir una (o tocar fuera) se pliega.
class TrackingBottomControls extends StatefulWidget {
  const TrackingBottomControls({super.key, this.onFinish});

  /// Ver [TrackingControlPanel.onFinish].
  final VoidCallback? onFinish;

  @override
  State<TrackingBottomControls> createState() => _TrackingBottomControlsState();
}

class _TrackingBottomControlsState extends State<TrackingBottomControls> {
  // El botón y la lista son una sola región: tocar en cualquiera de los dos no
  // cuenta como "tocar fuera"; tocar en cualquier otro lado pliega el menú.
  final Object _menuRegion = Object();

  bool _menuOpen = false;

  void _setMenuOpen(bool open) {
    if (_menuOpen != open) setState(() => _menuOpen = open);
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;

    return BlocListener<ExerciseTrackingBloc, ExerciseTrackingState>(
      // Al empezar una actividad el menú se pliega: mientras dura, no se puede
      // cambiar de ejercicio.
      listenWhen: (previous, current) =>
          current is ActiveExerciseState && previous is! ActiveExerciseState,
      listener: (_, _) => _setMenuOpen(false),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BlocBuilder<ExerciseTrackingBloc, ExerciseTrackingState>(
            builder: (context, state) {
              final open = _menuOpen && state is! ActiveExerciseState;

              return AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                alignment: Alignment.bottomLeft,
                child: open
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.only(bottom: spacing.sm),
                          child: TapRegion(
                            groupId: _menuRegion,
                            onTapOutside: (_) => _setMenuOpen(false),
                            child: _ExerciseTypeMenu(
                              selected: state.selectedType,
                              onSelected: (type) {
                                context.read<ExerciseTrackingBloc>().add(
                                  SelectExerciseTypeEvent(type),
                                );
                                _setMenuOpen(false);
                              },
                            ),
                          ),
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              );
            },
          ),
          TrackingControlPanel(
            typeMenuOpen: _menuOpen,
            onToggleTypeMenu: () => _setMenuOpen(!_menuOpen),
            typeMenuRegion: _menuRegion,
            onFinish: widget.onFinish,
          ),
        ],
      ),
    );
  }
}

/// Lista desplegable con los ejercicios; el elegido va resaltado.
class _ExerciseTypeMenu extends StatelessWidget {
  const _ExerciseTypeMenu({required this.selected, required this.onSelected});

  static const double _width = 200;

  final ExerciseType selected;
  final ValueChanged<ExerciseType> onSelected;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;

    return SizedBox(
      width: _width,
      child: GlassSurface(
        radius: 20,
        padding: EdgeInsets.all(spacing.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final type in ExerciseType.values)
              _ExerciseTypeMenuItem(
                type: type,
                isSelected: type == selected,
                onTap: () => onSelected(type),
              ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseTypeMenuItem extends StatelessWidget {
  const _ExerciseTypeMenuItem({
    required this.type,
    required this.isSelected,
    required this.onTap,
  });

  final ExerciseType type;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final fonts = context.fontsSize;
    final radius = BorderRadius.circular(spacing.radiusLg);

    return Semantics(
      button: true,
      selected: isSelected,
      label: type.label,
      excludeSemantics: true,
      child: Material(
        // Resaltado con el verde del tema y texto normal: el texto
        // "onSecondary" casi no se lee sobre el verde en tema oscuro.
        color: isSelected
            ? colors.secondary.withValues(alpha: 0.28)
            : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.sm + spacing.xs,
              vertical: spacing.sm + spacing.xxs,
            ),
            child: Row(
              children: [
                Icon(type.icon, size: context.iconSize.md, color: colors.textPrimary),
                SizedBox(width: spacing.sm + spacing.xs),
                Expanded(
                  child: Text(
                    type.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: fonts.caption,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (isSelected)
                  Icon(
                    Icons.check_rounded,
                    size: context.iconSize.md,
                    color: colors.textPrimary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Descartar borra la actividad: antes se confirmaba deslizando; ahora, con
/// un aviso de confirmación, para que un toque suelto no la pierda.
///
/// CAMBIO: fuera de TrackingControlPanel para que la pantalla de resumen use la
/// misma confirmación.
Future<void> confirmDiscardActivity(BuildContext context) async {
  final bloc = context.read<ExerciseTrackingBloc>();

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('¿Descartar actividad?'),
      content: const Text(
        'Se perderá el recorrido y todos los datos de esta actividad.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          // CAMBIO: el color por defecto (primary) casi no se lee.
          style: TextButton.styleFrom(
            foregroundColor: dialogContext.colors.textPrimary,
          ),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: dialogContext.colors.danger,
          ),
          child: const Text('Descartar'),
        ),
      ],
    ),
  );

  if (confirmed == true) bloc.add(DiscardExerciseEvent());
}

/// Panel de controles: botón central verde; a la izquierda, sin actividad, el
/// botón del menú de ejercicio y, en pausa, descartar; a la derecha, solo en
/// pausa, guardar. Los huecos laterales se conservan para que el botón central
/// no se mueva.
class TrackingControlPanel extends StatelessWidget {
  const TrackingControlPanel({
    super.key,
    this.typeMenuOpen = false,
    this.onToggleTypeMenu,
    this.typeMenuRegion,
    this.onFinish,
  });

  /// CAMBIO (resumen antes de guardar): qué hace el botón ✓. La pantalla de
  /// actividades abre el resumen; sin él, guarda directamente.
  final VoidCallback? onFinish;

  /// Si el menú de ejercicio está desplegado (solo cambia el indicador del
  /// botón).
  final bool typeMenuOpen;

  /// Abre o pliega el menú de ejercicio. Sin él, el panel no muestra el botón.
  final VoidCallback? onToggleTypeMenu;

  /// Región de toque compartida con la lista del menú (ver
  /// [TrackingBottomControls]).
  final Object? typeMenuRegion;

  static const double _sideSize = 56;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final colors = context.colors;

    return BlocBuilder<ExerciseTrackingBloc, ExerciseTrackingState>(
      builder: (context, state) {
        final bloc = context.read<ExerciseTrackingBloc>();
        final isPaused = state is ExercisePaused;
        final isTracking = state is TrackingExercise;
        final isIdle = state is! ActiveExerciseState;
        final toggleTypeMenu = onToggleTypeMenu;

        return GlassSurface(
          radius: 28,
          padding: EdgeInsets.symmetric(
            horizontal: spacing.md,
            vertical: spacing.sm + spacing.xs,
          ),
          child: Row(
            children: [
              SizedBox(
                width: _sideSize,
                height: _sideSize,
                child: _SideSlot(
                  child: isPaused
                      ? _SideActionButton(
                          key: const ValueKey('discard'),
                          icon: Icons.delete_outline_rounded,
                          color: colors.danger,
                          tooltip: 'Descartar actividad',
                          onPressed: () => confirmDiscardActivity(context),
                        )
                      : isIdle && toggleTypeMenu != null
                      ? _ExerciseTypeToggleButton(
                          key: const ValueKey('exercise-type'),
                          type: state.selectedType,
                          open: typeMenuOpen,
                          region: typeMenuRegion,
                          onPressed: toggleTypeMenu,
                        )
                      : null,
                ),
              ),

              Expanded(
                child: Center(
                  child: isTracking
                      ? _MainActionButton(
                          icon: Icons.pause_rounded,
                          tooltip: 'Pausar',
                          onPressed: () => bloc.add(PauseExerciseEvent()),
                        )
                      : isPaused
                      ? _MainActionButton(
                          icon: Icons.play_arrow_rounded,
                          tooltip: 'Reanudar',
                          onPressed: () => bloc.add(ResumeExerciseEvent()),
                        )
                      : _MainActionButton(
                          icon: Icons.play_arrow_rounded,
                          tooltip: 'Iniciar',
                          onPressed: () => bloc.add(StartExerciseEvent()),
                        ),
                ),
              ),

              SizedBox(
                width: _sideSize,
                height: _sideSize,
                child: _SideSlot(
                  child: isPaused
                      ? _SideActionButton(
                          key: const ValueKey('save'),
                          icon: Icons.check_rounded,
                          color: colors.success,
                          tooltip: 'Guardar actividad',
                          onPressed:
                              onFinish ?? () => bloc.add(SaveExerciseEvent()),
                        )
                      : null,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Hueco lateral del panel: el botón aparece y desaparece con un fundido.
class _SideSlot extends StatelessWidget {
  const _SideSlot({this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: child ?? const SizedBox.shrink(key: ValueKey('empty')),
    );
  }
}

/// Botón central: círculo verde grande (iniciar, pausar o reanudar).
class _MainActionButton extends StatelessWidget {
  const _MainActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  static const double _size = 72;

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Tooltip(
      message: tooltip,
      // CAMBIO (toques suaves): halo pastel alrededor. Es una sombra, así que
      // no cambia el tamaño del panel.
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: colors.softFill, spreadRadius: 6)],
        ),
        child: Material(
          color: colors.secondary,
          shape: const CircleBorder(),
          elevation: 4,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: SizedBox(
              width: _size,
              height: _size,
              // CAMBIO (paletas de color): icono legible en cualquier paleta.
              child: Icon(
                icon,
                size: 40,
                color: colors.readableOn(
                  colors.secondary,
                  preferred: colors.textPrimary,
                  minContrast: 4.5,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Base de los botones laterales: cuadrado redondeado de cristal claro (sigue
/// la opacidad de [kGlassOpacity]) para que se vea sobre el panel.
class _SideButtonShell extends StatelessWidget {
  const _SideButtonShell({
    required this.tooltip,
    required this.onPressed,
    required this.child,
    this.fill,
  });

  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;

  /// CAMBIO (toques suaves): relleno propio; null = cristal.
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const radius = BorderRadius.all(Radius.circular(16));

    return Tooltip(
      message: tooltip,
      child: Material(
        color:
            fill ??
            colors.surface.withValues(
              alpha: (kGlassOpacity + 0.2).clamp(0.0, 1.0),
            ),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: colors.onPrimary.withValues(alpha: isDark ? 0.7 : 0.6),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onPressed, child: Center(child: child)),
      ),
    );
  }
}

/// Botón lateral con un icono (descartar, guardar).
class _SideActionButton extends StatelessWidget {
  const _SideActionButton({
    super.key,
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return _SideButtonShell(
      tooltip: tooltip,
      onPressed: onPressed,
      child: Icon(icon, size: 26, color: color),
    );
  }
}

/// Botón que abre y pliega el menú de ejercicio: muestra el ejercicio elegido
/// y una flecha que indica si está plegado o desplegado.
class _ExerciseTypeToggleButton extends StatelessWidget {
  const _ExerciseTypeToggleButton({
    super.key,
    required this.type,
    required this.open,
    required this.region,
    required this.onPressed,
  });

  final ExerciseType type;
  final bool open;
  final Object? region;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    final button = _SideButtonShell(
      tooltip: 'Elegir ejercicio',
      onPressed: onPressed,
      fill: colors.softFill,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(type.icon, size: 24, color: colors.onSoftFill),
          AnimatedRotation(
            turns: open ? 0.5 : 0,
            duration: const Duration(milliseconds: 200),
            child: Icon(
              Icons.keyboard_arrow_up_rounded,
              size: 16,
              color: colors.onSoftFill.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );

    // Tocar el botón cuenta como "dentro" del menú (no lo pliega dos veces).
    return region == null ? button : TapRegion(groupId: region, child: button);
  }
}

// UC-202: aviso cuando la supervisión pausó la actividad por falta de movimiento.
class _AutoPauseNotice extends StatelessWidget {
  const _AutoPauseNotice();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Container(
      padding: EdgeInsets.all(spacing.sm),
      decoration: BoxDecoration(
        color: colors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.pause_circle_outline_rounded, color: colors.warning),
          SizedBox(width: spacing.sm),
          Expanded(
            child: CustomTextWidget(
              label:
                  'En pausa por falta de movimiento. Se reanuda cuando vuelvas a caminar.',
              fontSize: context.fontsSize.caption,
            ),
          ),
        ],
      ),
    );
  }
}

class _TileData {
  final String label;
  final String data;
  final String sufix;
  const _TileData({required this.label, required this.data, this.sufix = ''});
}
