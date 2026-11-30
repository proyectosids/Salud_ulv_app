// LISTADO DE OPCIONES (archivo nuevo)
//
// Una sola forma para todas las opciones del Perfil: grupos con título, filas
// con icono, nombre, valor actual y flecha, y un diálogo para elegir entre
// varias alternativas.

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/popups.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/soft_accents.dart';

/// Pone una línea entre las filas.
List<Widget> dividedSettings(BuildContext context, List<Widget> children) => [
  for (var i = 0; i < children.length; i++) ...[
    if (i > 0) Divider(height: 1, thickness: 1, color: context.colors.border),
    children[i],
  ],
];

/// Título y, debajo, una tarjeta con sus opciones.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: EdgeInsets.only(left: spacing.xs, bottom: spacing.sm),
            child: Text(
              title!,
              style: TextStyle(
                color: colors.softTitle,
                fontSize: context.fontsSize.body,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        // Material (y no Container) para que se vea el toque de cada fila.
        Material(
          color: colors.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(spacing.radiusLg),
            side: BorderSide(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: dividedSettings(context, children),
          ),
        ),
      ],
    );
  }
}

class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.enabled = true,
    this.busy = false,
    this.danger = false,
    this.trailingIcon = Icons.chevron_right_rounded,
  });

  final IconData icon;
  final String title;

  /// Valor actual o explicación corta.
  final String? subtitle;
  final VoidCallback? onTap;
  final bool enabled;

  /// Muestra un indicador de carga en lugar de la flecha.
  final bool busy;

  /// Acción que no se puede deshacer (en rojo).
  final bool danger;
  final IconData trailingIcon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final active = enabled && !busy;

    return Semantics(
      button: true,
      child: ListTile(
        enabled: active,
        contentPadding: EdgeInsets.symmetric(horizontal: context.spacing.md),
        leading: danger
            ? _DangerIcon(icon)
            : SoftIcon(icon, size: 40),
        title: Text(
          title,
          style: TextStyle(
            color: danger ? colors.danger : colors.textPrimary,
            fontSize: context.fontsSize.body,
          ),
        ),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(trailingIcon, color: colors.textSecondary),
        onTap: active ? onTap : null,
      ),
    );
  }
}

class _DangerIcon extends StatelessWidget {
  const _DangerIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final danger = context.colors.danger;

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: danger.withValues(alpha: 0.12),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: 22, color: danger),
    );
  }
}

/// Una alternativa de [showOptionsDialog].
class SettingsOption<T> {
  const SettingsOption({
    required this.value,
    required this.label,
    required this.icon,
    this.description,
    this.danger = false,
    this.dividerBefore = false,
  });

  final T value;
  final String label;
  final IconData icon;
  final String? description;
  final bool danger;
  final bool dividerBefore;
}

/// Diálogo con las alternativas; devuelve la elegida o null si se cierra.
Future<T?> showOptionsDialog<T>(
  BuildContext context, {
  required String title,
  required List<SettingsOption<T>> options,
  T? selected,
  String? footnote,
}) {
  return CustomDialog.show<T>(
    context,
    title: title,
    child: Builder(
      builder: (dialogContext) {
        final colors = dialogContext.colors;
        final spacing = dialogContext.spacing;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final option in options) ...[
              if (option.dividerBefore)
                Divider(height: spacing.md, color: colors.border),
              Padding(
                padding: EdgeInsets.only(bottom: spacing.sm),
                child: OptionTile(
                  icon: option.icon,
                  label: option.label,
                  description: option.description,
                  danger: option.danger,
                  selected: selected != null && option.value == selected,
                  onTap: () => Navigator.pop(dialogContext, option.value),
                ),
              ),
            ],
            if (footnote != null)
              Text(
                footnote,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: dialogContext.fontsSize.details,
                ),
              ),
          ],
        );
      },
    ),
  );
}

/// Caja de una alternativa; la elegida lleva borde de color y una marca.
class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.description,
    this.selected = false,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final String? description;
  final bool selected;
  final bool danger;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final radius = BorderRadius.circular(spacing.radiusMd);
    final text = danger ? colors.danger : colors.textPrimary;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? colors.secondary.withValues(alpha: 0.12)
            : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? colors.secondary : colors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.sm + spacing.xs,
            ),
            child: Row(
              children: [
                Icon(icon, size: context.iconSize.md, color: text),
                SizedBox(width: spacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color: text,
                          fontSize: context.fontsSize.caption,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (description != null)
                        Text(
                          description!,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: context.fontsSize.details,
                          ),
                        ),
                    ],
                  ),
                ),
                if (selected) Icon(Icons.check_rounded, color: text),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
