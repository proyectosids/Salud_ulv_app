
import 'package:flutter/material.dart';

import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

/// Un tramo de la barra (ej. "Normal", de 18.5 a 25).
class RangeSegment {
  const RangeSegment({
    required this.label,
    required this.color,
    this.end,
    this.weight = 1,
  }) : assert(weight > 0);

  /// Texto debajo del tramo ('' para no mostrar nada).
  final String label;
  final Color color;

  /// Valor donde termina este tramo. El último tramo puede dejarlo en null.
  final double? end;

  /// Ancho visual relativo. 1 = igual que los demás tramos.
  final double weight;
}

class ValueRangeIndicator extends StatelessWidget {
  const ValueRangeIndicator({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    this.title,
    this.segments,
    this.statusLabel,
    this.statusColor,
    this.statusIcon = Icons.check,
    this.description,
    this.decimals = 1,
    this.height = 12,
    this.markerSize = 22,
    this.borderRadius = 999,
    this.segmentGap = 3,
    this.showTitleAndValue = true,
    this.showSegmentLabels = true,
    this.showMinMax = false,
    this.showThumbValue = false,
    this.fontSize,
  }) : assert(segments == null || segments.length > 0);

  final double value;
  final double min;
  final double max;

  /// Título pequeño arriba.
  final String? title;

  /// Tramos de la barra.
  final List<RangeSegment>? segments;

  /// Texto de la píldora de estado.
  final String? statusLabel;

  /// Color de la píldora.
  final Color? statusColor;

  final IconData? statusIcon;

  /// Texto debajo de la barra. Lo que va entre **sale en negritas.
  final String? description;

  /// Decimales del valor grande.
  final int decimals;

  final double height;
  final double markerSize;
  final double borderRadius;

  /// Separación entre tramos.
  final double segmentGap;
  final double? fontSize;

  /// Muestra el encabezado.
  final bool showTitleAndValue;

  /// Muestra las etiquetas de cada tramo.
  final bool showSegmentLabels;

  /// Muestra los valores min y max.
  final bool showMinMax;

  /// Muestra el valor numérico dentro del círculo.
  final bool showThumbValue;

  List<RangeSegment> _defaultSegments(dynamic appColors) {
    final step = (max - min) / 4;

    return [
      RangeSegment(
        label: 'Bajo',
        color: appColors.low,
        end: min + step,
      ),
      RangeSegment(
        label: 'Normal',
        color: appColors.success,
        end: min + step * 2,
      ),
      RangeSegment(
        label: 'Alto',
        color: appColors.warning,
        end: min + step * 3,
      ),
      RangeSegment(
        label: 'Muy alto',
        color: appColors.danger,
      ),
    ];
  }

  // Color legible para texto/icono sobre un fondo del mismo tono.
  Color _readableOn(Color base, Brightness brightness) {
    final hsl = HSLColor.fromColor(base);

    return hsl
        .withLightness(
          brightness == Brightness.dark ? 0.78 : 0.24,
        )
        .toColor();
  }

  // Convierte 'texto **negrita** texto' en spans.
  List<InlineSpan> _parseBold(
    String text,
    TextStyle base,
    TextStyle bold,
  ) {
    final parts = text.split('**');

    return [
      for (int i = 0; i < parts.length; i++)
        if (parts[i].isNotEmpty)
          TextSpan(
            text: parts[i],
            style: i.isOdd ? bold : base,
          ),
    ];
  }

  Widget _buildStatusPill(
    BuildContext context,
    String text,
    Color color,
  ) {
    final spacing = context.spacing;
    final textColor = _readableOn(
      color,
      Theme.of(context).brightness,
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.xs,
      ),
      decoration: BoxDecoration(
        // Fondo más suave.
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (statusIcon != null) ...[
            Icon(
              statusIcon,
              size: 16,
              color: textColor,
            ),
            SizedBox(width: spacing.xs),
          ],
          Text(
            text,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w700,
              fontSize: context.fontsSize.caption,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appColors = context.colors;
    final spacing = context.spacing;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    // final effectiveFontSize = fontSize ?? context.fontsSize.details;

    // ---- Tramos y sus límites ----

    final segs = segments ?? _defaultSegments(appColors);
    final n = segs.length;
    final top = max < min ? min : max;

    final ends = <double>[];

    for (int i = 0; i < n; i++) {
      final raw = (i == n - 1) ? top : (segs[i].end ?? top);
      final previous = i == 0 ? min : ends[i - 1];

      ends.add(raw.clamp(previous, top).toDouble());
    }

    final starts = <double>[min, ...ends.take(n - 1)];

    // Tramo donde cae el valor actual.
    int active = n - 1;

    for (int i = 0; i < n; i++) {
      if (value <= ends[i]) {
        active = i;
        break;
      }
    }

    final span = ends[active] - starts[active];

    final fractionInSegment = span <= 0
        ? 0.0
        : ((value - starts[active]) / span)
            .clamp(0.0, 1.0)
            .toDouble();

    final pillColor = statusColor ?? segs[active].color;

    final titleText = title?.trim();
    final statusText = statusLabel?.trim();
    final descriptionText = description?.trim();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---------------------------------------------------------
        // 1. ENCABEZADO
        // Título + indicador a la izquierda.
        // Valor numérico a la derecha.
        // ---------------------------------------------------------

        if (showTitleAndValue) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (titleText != null && titleText.isNotEmpty)
                      CustomTextWidget(
                        label: titleText,
                        fontSize: context.fontsSize.body,
                        fontWeight: .w500,
                        color: appColors.textSecondary,
                      ),

                    if (statusText != null &&
                        statusText.isNotEmpty) ...[
                      SizedBox(height: spacing.xs),
                      _buildStatusPill(
                        context,
                        statusText,
                        pillColor,
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(width: 12),

              CustomTextWidget(
                label: value.toStringAsFixed(decimals),
                fontSize: context.fontsSize.display,
                fontWeight: FontWeight.w800,
              ),
            ],
          ),

          SizedBox(height: spacing.lg),
        ],

        // ---------------------------------------------------------
        // 2. BARRA SEGMENTADA + CÍRCULO + ETIQUETAS
        // ---------------------------------------------------------

        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;

            final totalGap = segmentGap * (n - 1);
            final usable = (width - totalGap)
                .clamp(0.0, double.infinity);

            final totalWeight = segs.fold<double>(
              0,
              (s, e) => s + e.weight,
            );

            final widths = <double>[
              for (final s in segs)
                usable * s.weight / totalWeight,
            ];

            final lefts = <double>[];
            double x = 0;

            for (int i = 0; i < n; i++) {
              lefts.add(x);
              x += widths[i] + segmentGap;
            }

            // El círculo se mueve dentro de su tramo.
            final center = lefts[active] +
                fractionInSegment * widths[active];

            final maxLeft = width - markerSize;

            final markerLeft = maxLeft <= 0
                ? 0.0
                : (center - markerSize / 2)
                    .clamp(0.0, maxLeft)
                    .toDouble();

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: markerSize,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      // Tramos de color con huecos entre ellos.
                      Row(
                        children: [
                          for (int i = 0; i < n; i++) ...[
                            Container(
                              width: widths[i],
                              height: height,
                              decoration: BoxDecoration(
                                // Colores ligeramente opacos.
                                color: segs[i].color.withValues(
                                  alpha: 0.78,
                                ),
                                borderRadius: BorderRadius.horizontal(
                                  left: Radius.circular(
                                    i == 0 ? borderRadius : 0,
                                  ),
                                  right: Radius.circular(
                                    i == n - 1 ? borderRadius : 0,
                                  ),
                                ),
                              ),
                            ),

                            if (i < n - 1)
                              SizedBox(width: segmentGap),
                          ],
                        ],
                      ),

                      // Círculo indicador.
                      Positioned(
                        left: markerLeft,
                        child: Container(
                          width: markerSize,
                          height: markerSize,
                          decoration: BoxDecoration(
                            color: colorScheme.surface,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colorScheme.onSurface,
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                blurRadius: 4,
                                color: colorScheme.shadow.withValues(
                                  alpha: 0.2,
                                ),
                              ),
                            ],
                          ),
                          child: showThumbValue
                              ? Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Padding(
                                      padding:
                                          const EdgeInsets.all(2),
                                      child: Text(
                                        value.toStringAsFixed(0),
                                        style:
                                            textTheme.labelSmall?.copyWith(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),

                // Etiquetas centradas bajo cada tramo.
                if (showSegmentLabels &&
                    segs.any((s) => s.label.isNotEmpty)) ...[
                  SizedBox(height: spacing.xs),

                  Row(
                    children: [
                      for (int i = 0; i < n; i++) ...[
                        SizedBox(
                          width: widths[i],
                          child: Text(
                            segs[i].label,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: appColors.textSecondary,
                              fontSize: context.fontsSize.caption,
                            ),
                          ),
                        ),

                        if (i < n - 1)
                          SizedBox(width: segmentGap),
                      ],
                    ],
                  ),
                ],
              ],
            );
          },
        ),

        // ---------------------------------------------------------
        // 3. LÍMITES MÍNIMO Y MÁXIMO (OPCIONAL)
        // ---------------------------------------------------------

        if (showMinMax) ...[
          const SizedBox(height: 4),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                min.toStringAsFixed(1),
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),

              Text(
                max.toStringAsFixed(1),
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],

        // ---------------------------------------------------------
        // 4. DESCRIPCIÓN CON NEGRITAS (**así**)
        // ---------------------------------------------------------

        if (descriptionText != null &&
            descriptionText.isNotEmpty) ...[
          SizedBox(height: spacing.md),

          Text.rich(
            TextSpan(
              children: _parseBold(
                descriptionText,
                TextStyle(
                  color: appColors.textPrimary,
                  fontSize: context.fontsSize.details,
                ),
                TextStyle(
                  color: appColors.textPrimary,
                  fontSize: context.fontsSize.details,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// EJEMPLO: ÍNDICE DE MASA CORPORAL
// ---------------------------------------------------------------------------

// ValueRangeIndicator(
//   title: 'Índice de masa corporal',
//   value: 24.2,
//   min: 10,
//   max: 40,
//   statusLabel: 'En rango',
//   segments: const [
//     RangeSegment(
//       label: 'Bajo',
//       color: Color(0xFF7BA7C9),
//       end: 18.5,
//     ),
//     RangeSegment(
//       label: 'Normal',
//       color: Color(0xFF3F9A5B),
//       end: 25,
//     ),
//     RangeSegment(
//       label: 'Sobrepeso',
//       color: Color(0xFFE3A72F),
//       end: 30,
//     ),
//     RangeSegment(
//       label: 'Obesidad',
//       color: Color(0xFFD9534F),
//     ),
//   ],
//   description:
//       'Para tu altura, el peso saludable va de **50 a 68 kg**. Estás en 66 kg.',
// );
