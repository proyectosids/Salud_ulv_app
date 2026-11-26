import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics_history.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/activity_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

// UC-304 · WIDGETS DEL HISTORIAL ANTROPOMÉTRICO (archivo nuevo)
// Mismo estilo que ActivityHistoryCard. Solo usan colores del tema.

/// Etiqueta que distingue lo básico de lo avanzado.
class AnthroTypeBadge extends StatelessWidget {
  const AnthroTypeBadge({super.key, required this.isAdvanced});

  final bool isAdvanced;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xs,
      ),
      decoration: BoxDecoration(
        color: isAdvanced ? colors.tertiary : colors.background,
        borderRadius: BorderRadius.circular(spacing.radiusLg),
        border: Border.all(
          color: isAdvanced ? colors.tertiary : colors.border,
        ),
      ),
      child: CustomTextWidget(
        label: isAdvanced ? 'Avanzado' : 'Básico',
        fontSize: context.fontsSize.details,
        fontWeight: FontWeight.w700,
        color: isAdvanced ? colors.textAlt : colors.textSecondary,
      ),
    );
  }
}

/// Tarjeta del listado: fecha, tipo de registro y sus datos separados en
/// básicos y avanzados.
class AnthroHistoryCard extends StatelessWidget {
  const AnthroHistoryCard({super.key, required this.record, this.onTap});

  final Anthropometrics record;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final date = record.registeredAt!;
    final isAdvanced = record.hasAdvancedData;

    List<AnthroAttribute> attributes({required bool advanced}) => [
      for (final attribute in anthroAttributes)
        if (attribute.isAdvanced == advanced &&
            attribute.valueOf(record) != null)
          attribute,
    ];

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(spacing.radiusLg),
        side: BorderSide(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CustomTextWidget(
                          label: formatDateWithWord(date),
                          fontSize: context.fontsSize.body,
                          fontWeight: FontWeight.w700,
                        ),
                        CustomTextWidget(
                          label: formatTime(date),
                          fontSize: context.fontsSize.details,
                          color: colors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                  AnthroTypeBadge(isAdvanced: isAdvanced),
                  SizedBox(width: spacing.xs),
                  Icon(
                    Icons.chevron_right,
                    size: context.iconSize.md,
                    color: colors.textSecondary,
                  ),
                ],
              ),
              SizedBox(height: spacing.sm),
              _ValuesGroup(
                title: 'Datos básicos',
                record: record,
                attributes: attributes(advanced: false),
              ),
              if (isAdvanced) ...[
                Divider(color: colors.border),
                _ValuesGroup(
                  title: 'Datos avanzados',
                  record: record,
                  attributes: attributes(advanced: true),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ValuesGroup extends StatelessWidget {
  const _ValuesGroup({
    required this.title,
    required this.record,
    required this.attributes,
  });

  final String title;
  final Anthropometrics record;
  final List<AnthroAttribute> attributes;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextWidget(
          label: title,
          fontSize: context.fontsSize.details,
          fontWeight: FontWeight.w700,
          color: colors.textSecondary,
        ),
        SizedBox(height: spacing.xs),
        Wrap(
          spacing: spacing.md,
          runSpacing: spacing.xs,
          children: [
            for (final attribute in attributes)
              CustomTextWidget(
                labelPrefix: attribute.shortTitle,
                prefixFontWeight: FontWeight.normal,
                prefixFontSize: context.fontsSize.caption,
                label:
                    ' ${attribute.valueOf(record)!.toStringAsFixed(attribute.decimals)}'
                    '${attribute.unit.isEmpty ? '' : ' ${attribute.unit}'}',
                fontSize: context.fontsSize.caption,
                fontWeight: FontWeight.w700,
              ),
          ],
        ),
      ],
    );
  }
}

/// Encabezado de mes de un listado de historial, con su cantidad.
class HistoryMonthHeader extends StatelessWidget {
  const HistoryMonthHeader({
    super.key,
    required this.month,
    required this.countLabel,
  });

  final DateTime month;

  /// P. ej. "3 Registros".
  final String countLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: context.spacing.sm),
      child: Row(
        children: [
          Expanded(
            child: CustomTextWidget(
              label: formatMonthYear(month),
              fontSize: context.fontsSize.title,
              fontWeight: FontWeight.w700,
            ),
          ),
          CustomTextWidget(
            label: countLabel,
            fontSize: context.fontsSize.caption,
            color: context.colors.textSecondary,
          ),
        ],
      ),
    );
  }
}
