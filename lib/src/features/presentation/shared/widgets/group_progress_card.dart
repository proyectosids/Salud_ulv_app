import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/usecase/group/group_progress.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/activity_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/group_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_cards.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_metric_chart.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/graphs.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/tab_bar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

// UC-402 · Sumatoria del grupo: dona con el aporte de la persona y barras del
// total por día (semana) o por semana (mes).
// CAMBIO (rediseño de la gráfica):
//  • La dona va llena (color del grupo) y el tramo de la persona en otro color,
//    con su porcentaje al centro; se va llenando con una animación.
//  • A la derecha, las sumatorias (pasos, distancia, tiempo y calorías) del
//    grupo y las propias, con ActivityStatsGrid.
//  • La tarjeta pasa a ser ActivitySectionCard (la misma del resto de la app).
// CAMBIO (portada y podio): periodo año, y la gráfica del grupo pasa a su
// propia tarjeta (GroupTrendCard).
// CAMBIO (gráfica como en Progreso): GroupTrendCard usa CustomDataChart, con
// barras o líneas y, en caminata, pasos o distancia.
// CAMBIO (botones más chicos): selectores compactos y total en tamaño título.

String activityTypeLabel(ActivityGroupType type) => switch (type) {
  ActivityGroupType.walk => 'Caminata',
  ActivityGroupType.running => 'Running',
  ActivityGroupType.cycling => 'Ciclismo',
};

class GroupProgressCard extends StatelessWidget {
  const GroupProgressCard({
    super.key,
    required this.progress,
    required this.members,
    required this.type,
    required this.period,
  });

  final GroupProgress progress;
  final List<GroupParticipant> members;
  final ActivityGroupType type;
  final ProgressPeriod period;

  String _format(double value) => type == ActivityGroupType.walk
      ? formatSteps(value.round())
      : formatKilometers(value);

  /// Cifra grande: la del grupo; en la etiqueta, la propia.
  List<ActivityStat> _stats() {
    final group = sumActivity(members, type, period);
    final mine = sumActivity(members.where((member) => member.isMe), type, period);
    final effortByPeriod = progress.effort[type];
    final effort = switch (period) {
      ProgressPeriod.week => effortByPeriod?.week,
      ProgressPeriod.month => effortByPeriod?.month,
      ProgressPeriod.year => effortByPeriod?.year,
    };
    ActivityStat stat(String name, String total, String own) =>
        (label: '$name · tú $own', value: total);

    return [
      if (type == ActivityGroupType.walk)
        stat('Pasos', formatCount(group.steps ?? 0), formatCount(mine.steps ?? 0)),
      stat('Distancia', formatKilometers(group.distanceMeters), formatKilometers(mine.distanceMeters)),
      if (effort != null) ...[
        stat('Tiempo', formatDurationLabel(effort.group.duration), formatDurationLabel(effort.mine.duration)),
        stat(
          'Calorías',
          '${formatCount(effort.group.calories.round())} kcal',
          '${formatCount(effort.mine.calories.round())} kcal',
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final total = groupTotal(members, type, period);
    final mine = myTotal(members, type, period);

    return ActivitySectionCard(
      title: 'Resumen del grupo',
      subtitle: switch (period) {
        ProgressPeriod.week => formatWeekRange(progress.week),
        ProgressPeriod.month => formatMonth(progress.month.start),
        ProgressPeriod.year => 'Año ${progress.year?.start.year ?? progress.month.start.year}',
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (total <= 0)
            CustomTextWidget(
              label: 'Todavía no hay actividad en este periodo.',
              fontSize: context.fontsSize.caption,
              color: colors.textSecondary,
            )
          else ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final size = (constraints.maxWidth * 0.5).clamp(100.0, 150.0);
                return Row(
                  children: [
                    ContributionDonut(
                      // Otra llave = vuelve a llenarse (periodo, actividad o recarga).
                      key: ValueKey((identityHashCode(progress), type, period)),
                      total: total,
                      mine: mine,
                      size: size,
                    ),
                    SizedBox(width: context.spacing.md),
                    Expanded(
                      child: ActivityStatsGrid(
                        columns: 1,
                        stats: _stats(),
                        // `tertiary` casi no se lee sobre el fondo oscuro.
                        valueColor: colors.textPrimary,
                      ),
                    ),
                  ],
                );
              },
            ),
            SizedBox(height: context.spacing.md),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: context.spacing.md,
              children: [
                _LegendItem(color: colors.warning, label: 'Tu aporte: ${_format(mine)}'),
                _LegendItem(color: colors.tertiary, label: 'Resto del grupo: ${_format(total - mine)}'),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Total del grupo por día (semana), por bloque de 7 días (mes) o por mes (año),
/// con el mismo estilo que la tarjeta "Progreso" del historial de actividades:
/// dato (en caminata), total grande, barras o líneas y la gráfica de la app.
class GroupTrendCard extends StatefulWidget {
  const GroupTrendCard({
    super.key,
    required this.progress,
    required this.type,
    required this.period,
  });

  final GroupProgress progress;
  final ActivityGroupType type;
  final ProgressPeriod period;

  @override
  State<GroupTrendCard> createState() => _GroupTrendCardState();
}

class _GroupTrendCardState extends State<GroupTrendCard> {
  ChartType _chart = ChartType.bar;
  /// En caminata se puede ver la distancia en lugar de los pasos.
  bool _distance = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final isWalk = widget.type == ActivityGroupType.walk;
    final steps = isWalk && !_distance;
    final points = progressBars(
      widget.progress,
      widget.type,
      widget.period,
      distance: !steps,
    );
    final total = points.fold<double>(0, (sum, point) => sum + point.value);
    // Sin actividad ya lo dice la tarjeta del resumen.
    if (progressBars(widget.progress, widget.type, widget.period).every((point) => point.value <= 0)) {
      return const SizedBox.shrink();
    }

    // La distancia llega en metros y se grafica en kilómetros. Desde 10,000 se
    // grafica en miles: si no, los números del eje se parten en dos renglones.
    final unit = steps ? 1.0 : 1 / 1000;
    final peak = points.fold<double>(0, (max, point) => point.value > max ? point.value : max);
    final thousands = peak * unit >= 10000;
    final scale = thousands ? unit / 1000 : unit;
    String format(double meters) =>
        steps ? formatSteps(meters.round()) : formatKilometers(meters);
    final isWeek = widget.period == ProgressPeriod.week;
    final isYear = widget.period == ProgressPeriod.year;
    final labels = [
      for (var i = 0; i < points.length; i++)
        isWeek
            ? formatShortWeekday(i + 1)
            : isYear
            ? formatShortMonth(i + 1)
            : points[i].label,
    ];

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.md),
      child: ActivitySectionCard(
        title: 'Progreso',
        subtitle:
            'Total del grupo por ${isWeek ? 'día' : isYear ? 'mes' : 'semana'}'
            '${thousands ? ', en miles de ${steps ? 'pasos' : 'km'}' : ''}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isWalk) ...[
              Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.sm,
                children: [
                  MetricChip(
                    label: 'Pasos',
                    icon: Icons.directions_walk,
                    selected: !_distance,
                    dense: true,
                    onTap: () => setState(() => _distance = false),
                  ),
                  MetricChip(
                    label: 'Distancia',
                    icon: Icons.straighten,
                    selected: _distance,
                    dense: true,
                    onTap: () => setState(() => _distance = true),
                  ),
                ],
              ),
              SizedBox(height: spacing.sm),
            ],
            CustomTextWidget(
              label: format(total),
              labelSuffix: 'total',
              fontSize: context.fontsSize.title,
              fontWeight: FontWeight.w800,
            ),
            SizedBox(height: spacing.sm),
            CustomTabBar(
              dense: true,
              pWidth: 200,
              initialIndex: _chart == ChartType.bar ? 0 : 1,
              selectedColor: colors.secondary.withAlpha(36),
              tabs: [
                TabItem(label: 'Barras', onTap: () => setState(() => _chart = ChartType.bar)),
                TabItem(label: 'Líneas', onTap: () => setState(() => _chart = ChartType.line)),
              ],
            ),
            SizedBox(height: spacing.md),
            CustomDataChart(
              // La llave reinicia la animación al cambiar de dato o periodo.
              key: ValueKey((widget.type, widget.period, _chart, _distance)),
              type: _chart,
              height: 180,
              xAxisTitle: '',
              yAxisTitle: '',
              maxPoints: points.length,
              maxLabels: isWeek ? 7 : 6,
              pointStyle: ChartPointStyle(
                isCurved: false,
                showDots: isWeek || isYear,
                barChartWidth: isYear ? 12 : 18,
              ),
              tooltipLabelBuilder: (value, label) => '${format(value / scale)}\n$label',
              values: [for (final point in points) point.value * scale],
              times: labels,
            ),
          ],
        ),
      ),
    );
  }
}

/// "25%"; "<1%" cuando se aportó algo pero redondea a cero.
String contributionLabel(double mine, double total) {
  final share = total <= 0 ? 0.0 : mine / total * 100;
  if (share > 0 && share < 0.5) return '<1%';
  if (share < 100 && share >= 99.5) return '>99%';
  return '${share.round()}%';
}

/// Dona llena del total del grupo con el tramo de la persona en otro color. Se
/// llena en el sentido del reloj al aparecer.
class ContributionDonut extends StatelessWidget {
  const ContributionDonut({
    super.key,
    required this.total,
    required this.mine,
    required this.size,
  });

  final double total;
  final double mine;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final thickness = size * 0.14;
    final label = contributionLabel(mine, total);

    return Semantics(
      label: 'Tu aporte es $label del total del grupo',
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 1100),
              curve: Curves.easeInOutCubic,
              builder: (context, t, _) {
                final filled = total * t;
                final own = filled < mine ? filled : mine;
                PieChartSectionData section(double value, Color color) => PieChartSectionData(
                  value: value,
                  color: color,
                  radius: thickness,
                  showTitle: false,
                );
                return PieChart(
                  duration: Duration.zero,
                  PieChartData(
                    startDegreeOffset: -90,
                    sectionsSpace: 0,
                    centerSpaceRadius: size / 2 - thickness,
                    sections: [
                      section(own, colors.warning),
                      section(filled - own, colors.tertiary),
                      // Lo que falta por llenar.
                      section(total - filled, Colors.transparent),
                    ],
                  ),
                );
              },
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CustomTextWidget(
                  label: label,
                  fontSize: context.fontsSize.headline,
                  fontWeight: FontWeight.w800,
                ),
                CustomTextWidget(
                  label: 'tu aporte',
                  fontSize: context.fontsSize.details,
                  color: colors.textSecondary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 10, color: color),
        SizedBox(width: context.spacing.xs),
        Flexible(
          child: CustomTextWidget(label: label, fontSize: context.fontsSize.caption),
        ),
      ],
    );
  }
}
