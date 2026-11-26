import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/usecase/group/group_progress.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/activity_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/group_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_cards.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

// UC-402 · Sumatoria del grupo: dona con el aporte de la persona y barras del
// total por día (semana) o por semana (mes).
// CAMBIO (rediseño de la gráfica):
//  • La dona va llena (color del grupo) y el tramo de la persona en otro color,
//    con su porcentaje al centro; se va llenando con una animación.
//  • A la derecha, las sumatorias (pasos, distancia, tiempo y calorías) del
//    grupo y las propias, con ActivityStatsGrid.
//  • La tarjeta pasa a ser ActivitySectionCard (la misma del resto de la app).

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
    final effort = period == ProgressPeriod.week ? effortByPeriod?.week : effortByPeriod?.month;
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
    final bars = progressBars(progress, type, period);
    final highest = bars.fold<double>(0, (max, bar) => bar.value > max ? bar.value : max);

    return ActivitySectionCard(
      title: 'Resumen del grupo',
      subtitle: period == ProgressPeriod.week
          ? formatWeekRange(progress.week)
          : formatMonth(progress.month.start),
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
            SizedBox(height: context.spacing.lg),
            SizedBox(
              height: 140,
              child: BarChart(
                BarChartData(
                  maxY: highest <= 0 ? 1 : highest * 1.15,
                  borderData: FlBorderData(show: false),
                  gridData: const FlGridData(show: false),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                        _format(rod.toY),
                        TextStyle(color: colors.textAlt, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    topTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        // Sin este alto las letras de los días salen cortadas.
                        reservedSize: 30,
                        getTitlesWidget: (value, meta) => SideTitleWidget(
                          meta: meta,
                          child: Text(
                            bars[value.toInt()].label,
                            style: TextStyle(color: colors.textSecondary),
                          ),
                        ),
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < bars.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [BarChartRodData(toY: bars[i].value, color: colors.tertiary, width: 16)],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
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
