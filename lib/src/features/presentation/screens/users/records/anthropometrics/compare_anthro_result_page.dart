import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:salud_ulv_app/src/core/data/source/local/sqflite/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics_comparison.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/compare_usecase.dart';

import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_state.dart';

import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/comparison_charts.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/comparison_tiles.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

// UC-303 · PANTALLA DE RESULTADOS (archivo nuevo)
// Pasos 4 y 5 del flujo normal: compara los dos registros elegidos y
// presenta estadísticas, porcentaje de aumento/disminución y gráficas.
//
// Orden de lectura (de lo general a lo detallado), siguiendo apps de
// seguimiento corporal que comparan dos mediciones:
//   1. Qué se compara: ambos registros lado a lado (dos columnas).
//   2. Resumen: cuántas métricas subieron / bajaron / siguen igual.
//   3. Detalle por métrica: anterior → reciente, cambio y %.
//   4. Gráficas.
//
// Si la comparación falla (postcondición de fallo) no se muestra ningún
// dato comparado, solo el motivo y la opción de volver.
class CompareAnthroResultPage extends StatelessWidget {
  const CompareAnthroResultPage({
    super.key,
    required this.firstAnthropometricID,
    required this.secondAnthropometricID,
  });

  final String firstAnthropometricID;
  final String secondAnthropometricID;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => CompareAnthroBloc(
        compareAnthroUsecase: CompareAnthroUsecase(
          AnthroLocalStorage(),
          CurrentUserSession(),
        ),
      )..add(AnthroCompareEvent(firstAnthropometricID, secondAnthropometricID)),
      child: const _CompareAnthroResultView(),
    );
  }
}

class _CompareAnthroResultView extends StatelessWidget {
  const _CompareAnthroResultView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        elevation: 0,
        title: CustomTextWidget(
          label: 'Comparación',
          fontWeight: FontWeight.w700,
          fontSize: context.fontsSize.headline,
        ),
      ),
      body: SafeArea(
        child: BlocBuilder<CompareAnthroBloc, AnthroState>(
          builder: (context, state) {
            if (state is AnthroCompared) {
              return _ComparisonContent(comparison: state.comparison);
            }

            if (state is AnthroError) {
              return _CompareErrorView(message: state.message);
            }

            return const Center(child: CircularProgressIndicator());
          },
        ),
      ),
    );
  }
}

class _ComparisonContent extends StatelessWidget {
  const _ComparisonContent({required this.comparison});

  final AnthroComparison comparison;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;

    // Porcentaje de variación por métrica (se omiten las no definidas).
    final percentBars = [
      for (final metric in comparison.allMetrics)
        if (metric.percentageChange != null)
          PercentChangeBar(
            label: metric.shortTitle,
            percentage: metric.percentageChange!,
          ),
    ];

    // Barras agrupadas: solo métricas en kg, para que compartan escala.
    final kilogramMetrics = comparison.allMetrics
        .where((metric) => metric.unit == 'kg')
        .toList();

    return SingleChildScrollView(
      padding: EdgeInsets.all(spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PeriodHeader(comparison: comparison),
          SizedBox(height: spacing.lg),

          TrendSummaryRow(
            increased: comparison.countByTrend(AnthroTrend.increased),
            decreased: comparison.countByTrend(AnthroTrend.decreased),
            unchanged: comparison.countByTrend(AnthroTrend.unchanged),
          ),
          SizedBox(height: spacing.xl),

          const _SectionTitle(label: 'Datos básicos'),
          SizedBox(height: spacing.md),
          _MetricCardList(metrics: comparison.basicMetrics),
          SizedBox(height: spacing.xl),

          const _SectionTitle(label: 'Datos avanzados'),
          SizedBox(height: spacing.md),
          if (comparison.hasAdvancedMetrics)
            _MetricCardList(metrics: comparison.advancedMetrics)
          else
            const _AdvancedUnavailableNote(),
          SizedBox(height: spacing.xl),

          const _SectionTitle(label: 'Gráficas'),
          SizedBox(height: spacing.md),
          if (percentBars.isNotEmpty)
            _ChartCard(
              title: 'Variación porcentual',
              description:
                  'Cuánto cambió cada dato respecto al registro anterior.',
              child: PercentChangeBarChart(bars: percentBars),
            ),
          if (kilogramMetrics.isNotEmpty) ...[
            SizedBox(height: spacing.md),
            _ChartCard(
              title: comparison.hasAdvancedMetrics
                  ? 'Peso y composición corporal (kg)'
                  : 'Peso (kg)',
              description: 'Valor de cada registro, uno junto al otro.',
              child: ComparisonBarChart(
                previousLabel: 'Anterior',
                currentLabel: 'Reciente',
                unit: 'kg',
                groups: [
                  for (final metric in kilogramMetrics)
                    ComparisonBarGroup(
                      label: metric.shortTitle,
                      previousValue: metric.previousValue,
                      currentValue: metric.currentValue,
                    ),
                ],
              ),
            ),
          ],
          SizedBox(height: spacing.lg),
        ],
      ),
    );
  }
}

/// Encabezado: los dos registros lado a lado (patrón de dos columnas) y el
/// tiempo transcurrido entre ambos.
class _PeriodHeader extends StatelessWidget {
  const _PeriodHeader({required this.comparison});

  final AnthroComparison comparison;

  String get _daysText {
    final days = comparison.daysBetween;
    if (days == 0) return 'Registros del mismo día';
    if (days == 1) return '1 día entre ambos registros';
    return '$days días entre ambos registros';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(spacing.radiusMd),
        border: Border.all(color: colors.border),
        boxShadow: context.shadows.sm(),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _PeriodColumn(
                  caption: 'Anterior',
                  record: comparison.previous,
                ),
              ),
              Padding(
                padding: EdgeInsets.only(top: spacing.lg),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: context.iconSize.md,
                  color: colors.textSecondary,
                ),
              ),
              Expanded(
                child: _PeriodColumn(
                  caption: 'Reciente',
                  record: comparison.current,
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          const CustomDivider(),
          SizedBox(height: spacing.sm),
          CustomTextWidget(
            label: _daysText,
            fontSize: context.fontsSize.caption,
            color: colors.textSecondary,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _PeriodColumn extends StatelessWidget {
  const _PeriodColumn({required this.caption, required this.record});

  final String caption;
  final Anthropometrics record;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final date = record.registeredAt!;

    return Column(
      children: [
        CustomTextWidget(
          label: caption,
          fontSize: context.fontsSize.details,
          color: colors.textSecondary,
          textAlign: TextAlign.center,
        ),
        SizedBox(height: context.spacing.xs),
        CustomTextWidget(
          label: formatDateWithWord(date),
          fontSize: context.fontsSize.body,
          fontWeight: FontWeight.w700,
          textAlign: TextAlign.center,
        ),
        CustomTextWidget(
          label: formatTime(date),
          fontSize: context.fontsSize.caption,
          color: colors.textSecondary,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return CustomTextWidget(
      label: label,
      fontSize: context.fontsSize.title,
      fontWeight: FontWeight.w700,
    );
  }
}

class _MetricCardList extends StatelessWidget {
  const _MetricCardList({required this.metrics});

  final List<AnthroMetricComparison> metrics;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < metrics.length; i++) ...[
          if (i > 0) SizedBox(height: context.spacing.sm + 4),
          AnthroMetricComparisonCard(metric: metrics[i]),
        ],
      ],
    );
  }
}

/// Aviso cuando alguno de los dos registros no tiene datos avanzados.
class _AdvancedUnavailableNote extends StatelessWidget {
  const _AdvancedUnavailableNote();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(spacing.radiusMd),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: context.iconSize.md,
            color: colors.textSecondary,
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: CustomTextWidget(
              label:
                  'Para comparar datos avanzados, ambos registros deben tenerlos. '
                  'Agrégalos desde el registro correspondiente.',
              fontSize: context.fontsSize.caption,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.title,
    required this.description,
    required this.child,
  });

  final String title;
  final String description;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(spacing.radiusMd),
        border: Border.all(color: colors.border),
        boxShadow: context.shadows.sm(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomTextWidget(
            label: title,
            fontSize: context.fontsSize.body,
            fontWeight: FontWeight.w700,
          ),
          SizedBox(height: spacing.xs),
          CustomTextWidget(
            label: description,
            fontSize: context.fontsSize.caption,
            color: colors.textSecondary,
          ),
          SizedBox(height: spacing.md),
          child,
        ],
      ),
    );
  }
}

/// Postcondición de fallo: no se compara nada; se explica por qué.
class _CompareErrorView extends StatelessWidget {
  const _CompareErrorView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Center(
      child: Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: context.iconSize.xxl,
              color: colors.danger,
            ),
            SizedBox(height: spacing.lg),
            CustomTextWidget(
              label: message,
              fontSize: context.fontsSize.body,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: spacing.lg),
            SimpleButton(
              label: 'Volver',
              fullWidth: true,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}
