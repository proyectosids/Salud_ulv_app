// RACHA DE ACTIVIDAD (archivo nuevo, UC-209)
//
// [StreakSection] carga la racha y la muestra en una de dos tarjetas:
// - [StreakSection.week] (Inicio): racha, semana y totales de la semana. No se
//   muestra mientras no haya ninguna actividad (Inicio tiene su vista vacía).
// - [StreakSection.progress] (Progreso): días de racha en grande, mejor racha y
//   la semana. Sin racha ofrece comenzar una actividad.
//
// Se vuelve a calcular al guardar o descartar una actividad, al regresar a la
// pantalla y al volver a la app (puede haber cambiado el día).

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/cycling_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/running_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/walk_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/models/streak.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_streak.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/streak_bloc/streak_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/streak_bloc/streak_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/streak_bloc/streak_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/start_activity_button.dart';

enum _StreakVariant { week, progress }

class StreakSection extends StatelessWidget {
  const StreakSection.week({super.key, this.useCase, this.bottomSpacing = 0})
    : _variant = _StreakVariant.week;

  const StreakSection.progress({
    super.key,
    this.useCase,
    this.bottomSpacing = 0,
  }) : _variant = _StreakVariant.progress;

  /// Se reemplaza en las pruebas; por defecto lee las bases del teléfono.
  final IGetStreakUseCase? useCase;

  /// Espacio bajo la tarjeta, solo cuando se muestra.
  final double bottomSpacing;

  final _StreakVariant _variant;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => StreakBloc(
        useCase:
            useCase ??
            GetStreakUseCase([
              WalkRepo(),
              RunningRepo(),
              CyclingRepo(),
            ], CurrentUserSession()),
      ),
      child: _StreakView(variant: _variant, bottomSpacing: bottomSpacing),
    );
  }
}

class _StreakView extends StatefulWidget {
  const _StreakView({required this.variant, required this.bottomSpacing});

  final _StreakVariant variant;
  final double bottomSpacing;

  @override
  State<_StreakView> createState() => _StreakViewState();
}

class _StreakViewState extends State<_StreakView> {
  late final AppLifecycleListener _lifecycle;
  bool _wasCurrent = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _load);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Al abrir y al regresar de otra pantalla (p. ej. tras borrar registros).
    final isCurrent = ModalRoute.isCurrentOf(context) ?? true;
    if (isCurrent && !_wasCurrent) _load();
    _wasCurrent = isCurrent;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _load() => context.read<StreakBloc>().add(const LoadStreakEvent());

  @override
  Widget build(BuildContext context) {
    return BlocListener<ExerciseTrackingBloc, ExerciseTrackingState>(
      listenWhen: (previous, current) =>
          current is ExerciseSaved ||
          current is ExerciseAutoStopped ||
          current is ExerciseDiscarded,
      listener: (context, _) => _load(),
      child: BlocBuilder<StreakBloc, StreakState>(
        builder: (context, state) {
          if (state is StreakError) {
            return Padding(
              padding: EdgeInsets.only(bottom: widget.bottomSpacing),
              child: Text(
                state.message,
                style: TextStyle(color: context.colors.textSecondary),
              ),
            );
          }
          if (state is! StreakLoaded) return const SizedBox.shrink();

          final summary = state.summary;
          if (widget.variant == _StreakVariant.week && !summary.hasHistory) {
            return const SizedBox.shrink();
          }

          return Padding(
            padding: EdgeInsets.only(bottom: widget.bottomSpacing),
            child: widget.variant == _StreakVariant.week
                ? StreakWeekCard(summary: summary)
                : StreakProgressCard(summary: summary),
          );
        },
      ),
    );
  }
}

/// Tiempo activo de la semana: "45 min" o "2 h 50 min".
String weekDurationLabel(Duration time) => time.inHours == 0
    ? '${time.inMinutes} min'
    : '${time.inHours} h ${time.inMinutes % 60} min';

String streakDaysLabel(int days) => days == 1 ? '1 día' : '$days días';

String streakTitle(StreakSummary summary) => summary.current == 0
    ? '¡Enciende tu racha!'
    : '${streakDaysLabel(summary.current)} de racha';

String streakMessage(StreakSummary summary) {
  if (summary.current > 0) {
    return summary.activeToday
        ? '¡Cada día cuenta! Sigue así.'
        : 'Haz una actividad hoy para no perderla.';
  }
  return summary.hasHistory
      ? 'Una actividad hoy la vuelve a encender.'
      : 'Haz tu primera actividad para empezar.';
}

/// Tarjeta de Inicio.
class StreakWeekCard extends StatelessWidget {
  const StreakWeekCard({super.key, required this.summary});

  final StreakSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final detail = TextStyle(
      color: colors.textSecondary,
      fontSize: context.fontsSize.details,
    );

    return _StreakContainer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StreakHeader(
            summary: summary,
            trailing: '${summary.weekActiveDays} de 7 días',
          ),
          SizedBox(height: spacing.sm),
          StreakWeekRow(week: summary.week),
          SizedBox(height: spacing.sm),
          SizedBox(
            width: double.infinity,
            child: Text(
              '${(summary.weekDistanceMeters / 1000).toStringAsFixed(1)} km'
              ' · ${weekDurationLabel(summary.weekDuration)}'
              ' · ${summary.weekCalories.round()} kcal',
              textAlign: TextAlign.center,
              style: detail,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta de la parte superior de Progreso.
class StreakProgressCard extends StatelessWidget {
  const StreakProgressCard({super.key, required this.summary});

  final StreakSummary summary;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;

    return _StreakContainer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StreakHeader(
            summary: summary,
            trailing: summary.best > 0
                ? 'Mejor: ${streakDaysLabel(summary.best)}'
                : null,
          ),
          SizedBox(height: spacing.sm),
          StreakWeekRow(week: summary.week),
          if (summary.current == 0) ...[
            SizedBox(height: spacing.sm),
            const Center(child: StartActivityButton()),
          ],
        ],
      ),
    );
  }
}

/// Llama, título y mensaje; a la derecha, un dato corto.
class _StreakHeader extends StatelessWidget {
  const _StreakHeader({required this.summary, this.trailing});

  final StreakSummary summary;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final detail = TextStyle(
      color: colors.textSecondary,
      fontSize: context.fontsSize.details,
    );

    return Row(
      children: [
        _Flame(lit: summary.current > 0, size: 22),
        SizedBox(width: spacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                streakTitle(summary),
                style: TextStyle(
                  color: colors.softTitle,
                  fontSize: context.fontsSize.body,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(streakMessage(summary), style: detail),
            ],
          ),
        ),
        if (trailing != null) ...[
          SizedBox(width: spacing.sm),
          // Con letra grande baja de línea en vez de desbordarse.
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 96),
            child: Text(
              trailing!,
              textAlign: TextAlign.right,
              style: detail.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ],
    );
  }
}

/// Los siete días de la semana con su estado.
class StreakWeekRow extends StatelessWidget {
  const StreakWeekRow({super.key, required this.week});

  static const _letters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
  static const _names = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  final List<StreakDay> week;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Row(
      children: [
        for (var i = 0; i < week.length; i++)
          Expanded(
            child: Semantics(
              label:
                  '${_names[i]}${week[i].isToday ? ', hoy' : ''}: '
                  '${_statusText(week[i].status)}',
              excludeSemantics: true,
              child: Column(
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: week[i].isToday ? colors.secondary : null,
                    ),
                    child: Text(
                      _letters[i],
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        color: week[i].isToday
                            ? colors.readableOn(
                                colors.secondary,
                                preferred: colors.surface,
                              )
                            : colors.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  _DayMark(status: week[i].status),
                ],
              ),
            ),
          ),
      ],
    );
  }

  static String _statusText(StreakDayStatus status) => switch (status) {
    StreakDayStatus.active => 'con actividad',
    StreakDayStatus.missed => 'sin actividad',
    StreakDayStatus.pending => 'pendiente',
    StreakDayStatus.none => 'sin registro',
    StreakDayStatus.future => 'por venir',
  };
}

class _DayMark extends StatelessWidget {
  const _DayMark({required this.status});

  final StreakDayStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = math.min(26.0, constraints.maxWidth - 2);
        final active = status == StreakDayStatus.active;
        final pending = status == StreakDayStatus.pending;

        return Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? colors.warning.withValues(alpha: 0.2) : null,
            border: active
                ? null
                : Border.all(
                    color: pending
                        ? colors.warning
                        : colors.textSecondary.withValues(alpha: 0.25),
                    width: pending ? 2 : 1,
                  ),
          ),
          child: switch (status) {
            StreakDayStatus.active => _Flame(lit: true, size: size * 0.55),
            StreakDayStatus.missed => FaIcon(
              FontAwesomeIcons.xmark,
              size: size * 0.45,
              color: colors.textSecondary,
            ),
            _ => null,
          },
        );
      },
    );
  }
}

class _Flame extends StatelessWidget {
  const _Flame({required this.lit, required this.size});

  final bool lit;
  final double size;

  @override
  Widget build(BuildContext context) => FaIcon(
    FontAwesomeIcons.fire,
    size: size,
    color: lit ? context.colors.warning : context.colors.textSecondary,
  );
}

class _StreakContainer extends StatelessWidget {
  const _StreakContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    // Mismo estilo que ActivitySectionCard.
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(spacing.sm + spacing.xs),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(spacing.radiusLg + 4),
        border: Border.all(color: colors.border),
        boxShadow: context.shadows.md(),
      ),
      child: child,
    );
  }
}
