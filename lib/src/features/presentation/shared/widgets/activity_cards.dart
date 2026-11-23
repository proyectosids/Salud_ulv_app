import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/progress_meter.dart';

// UC-203 · TARJETAS DE ACTIVIDAD (archivo nuevo)
// Piezas del diseño "Actividad": tarjetas con título, sombra suave y cifras
// grandes. Genéricas (reciben texto ya formateado) para reutilizarlas en
// caminata, running y ciclismo. Solo usan colores del tema:
// `tertiary` para las cifras (petróleo en claro, lima en oscuro).

/// Etiqueta + valor ya formateado, p. ej. ("Tiempo", "25:02 min").
typedef ActivityStat = ({String label, String value});

/// Tarjeta con título (p. ej. "Resumen", "Ruta recorrida", "Estadísticas").
class ActivitySectionCard extends StatelessWidget {
  const ActivitySectionCard({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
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
        borderRadius: BorderRadius.circular(spacing.radiusLg + 4),
        border: Border.all(color: colors.border),
        boxShadow: context.shadows.md(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomTextWidget(
            label: title,
            fontSize: context.fontsSize.title,
            fontWeight: FontWeight.w700,
          ),
          SizedBox(height: spacing.md),
          child,
        ],
      ),
    );
  }
}

/// Contenido de la tarjeta "Resumen": anillo de progreso a la izquierda y, a
/// la derecha, un titular y filas etiqueta/valor.
class ActivitySummaryContent extends StatelessWidget {
  const ActivitySummaryContent({
    super.key,
    required this.ringAmount,
    required this.ringGoal,
    required this.ringLabel,
    required this.headlineCaption,
    required this.headline,
    required this.rows,
    this.ringDecimals = 0,
  });

  final num ringAmount;
  final num ringGoal;
  final String ringLabel;
  final int ringDecimals;

  /// Texto pequeño sobre el titular, p. ej. "Has completado".
  final String headlineCaption;

  /// Cifra destacada, p. ej. "2283 pasos".
  final String headline;

  final List<ActivityStat> rows;

  /// Ancho mínimo para mostrar el anillo junto a los datos (150 del anillo +
  /// 16 de separación + ~114 para filas legibles).
  static const _sideBySideMinWidth = 280.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final fonts = context.fontsSize;

    // Verde en claro, lima en oscuro (ambos se leen sobre su superficie).
    final ringColor = Theme.of(context).brightness == Brightness.dark
        ? colors.tertiary
        : colors.secondary;

    final ring = CircularProgressMeter(
      amount: ringAmount,
      goalAmount: ringGoal,
      label: ringLabel,
      size: 150,
      strokeWidth: 12,
      decimals: ringDecimals,
      progressColor: ringColor,
    );

    Widget details({required bool expanded}) {
      final column = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomTextWidget(
            label: headlineCaption,
            fontSize: fonts.caption,
            color: colors.textSecondary,
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: CustomTextWidget(
              label: headline,
              fontSize: fonts.title,
              fontWeight: FontWeight.w800,
              color: colors.tertiary,
            ),
          ),
          Divider(color: colors.border, height: spacing.lg),
          for (final row in rows)
            Padding(
              padding: EdgeInsets.symmetric(vertical: spacing.xs),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CustomTextWidget(
                    label: row.label,
                    fontSize: fonts.details,
                    color: colors.textSecondary,
                  ),
                  SizedBox(width: spacing.xs),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: CustomTextWidget(
                        label: row.value,
                        fontSize: fonts.body,
                        fontWeight: FontWeight.w700,
                        color: colors.tertiary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
      return expanded ? Expanded(child: column) : column;
    }

    // Con poco ancho (teléfonos pequeños) el anillo ocupa demasiado para ir
    // junto a los datos: se apila (anillo arriba, datos abajo).
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _sideBySideMinWidth) {
          return Column(
            children: [
              ring,
              SizedBox(height: spacing.md),
              details(expanded: false),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ring,
            SizedBox(width: spacing.md),
            details(expanded: true),
          ],
        );
      },
    );
  }
}

/// Cuadrícula de datos (etiqueta arriba, cifra abajo), 3 por fila. Se adapta
/// al ancho: sin scroll horizontal ni textos cortados.
class ActivityStatsGrid extends StatelessWidget {
  const ActivityStatsGrid({super.key, required this.stats, this.columns = 3});

  final List<ActivityStat> stats;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final fonts = context.fontsSize;

    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = spacing.md;
        final itemWidth =
            (constraints.maxWidth - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: spacing.md,
          children: [
            for (final stat in stats)
              SizedBox(
                width: itemWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomTextWidget(
                      label: stat.label,
                      fontSize: fonts.details,
                      color: colors.textSecondary,
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: CustomTextWidget(
                        label: stat.value,
                        fontSize: fonts.title,
                        fontWeight: FontWeight.w800,
                        color: colors.tertiary,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Espacio de una tarjeta mientras sus datos cargan, o aviso cuando la
/// actividad no tiene datos registrados (muestras vacías o con error).
class ActivitySectionPlaceholder extends StatelessWidget {
  const ActivitySectionPlaceholder({super.key, required this.isLoading});

  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 120,
      child: Center(
        child: isLoading
            ? const CircularProgressIndicator()
            : CustomTextWidget(
                label: 'Esta actividad no tiene datos registrados',
                fontSize: context.fontsSize.body,
                textAlign: TextAlign.center,
              ),
      ),
    );
  }
}
