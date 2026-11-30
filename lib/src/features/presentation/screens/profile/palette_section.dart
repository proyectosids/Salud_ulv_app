// PERFIL > APARIENCIA > PALETA DE COLORES (archivo nuevo)
//
// Fila que abre las paletas de [AppPalette] como círculos de color. Al tocar
// una, la app cambia al instante y la elección queda guardada en el teléfono
// (ThemeController, shared_preferences). El cuadro sigue abierto para poder
// comparar.
//
// CAMBIO (listado uniforme): la fila es un SettingsTile y las paletas se
// muestran en un diálogo (antes un panel inferior).

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/popups.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/settings_tiles.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';

class PaletteSelector extends StatelessWidget {
  const PaletteSelector({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = ThemeControllerScope.of(context).palette;

    return SettingsTile(
      icon: Icons.palette_rounded,
      title: 'Paleta de colores',
      subtitle: palette.label,
      onTap: () => CustomDialog.show<void>(
        context,
        title: 'Paleta de colores',
        child: const _PaletteGrid(),
      ),
    );
  }
}

class _PaletteGrid extends StatelessWidget {
  const _PaletteGrid();

  @override
  Widget build(BuildContext context) {
    final controller = ThemeControllerScope.of(context);
    final spacing = context.spacing;

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: spacing.sm,
      runSpacing: spacing.md,
      children: [
        for (final palette in AppPalette.values)
          _PaletteOption(
            palette: palette,
            selected: palette == controller.palette,
            onTap: () => controller.setPalette(palette),
          ),
      ],
    );
  }
}

class _PaletteOption extends StatelessWidget {
  const _PaletteOption({
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  static const double _width = 76;
  static const double _circle = 56;

  final AppPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // Cada círculo muestra su paleta en el modo (claro u oscuro) actual.
    final preview = palette.colorsFor(Theme.of(context).brightness);

    return Semantics(
      button: true,
      selected: selected,
      label: 'Paleta ${palette.label}',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        key: ValueKey('palette-${palette.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(context.spacing.radiusMd),
        child: SizedBox(
          width: _width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: _circle,
                height: _circle,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? colors.textPrimary : colors.border,
                    width: selected ? 2.5 : 1,
                  ),
                ),
                // Mitad izquierda: primary. Derecha: secondary y tertiary.
                child: ClipOval(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: ColoredBox(color: preview.primary)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: ColoredBox(color: preview.secondary),
                            ),
                            Expanded(
                              child: ColoredBox(color: preview.tertiary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: context.spacing.sm / 2),
              Text(
                palette.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: context.fontsSize.details,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
              Icon(
                Icons.check_rounded,
                size: 16,
                color: selected ? colors.textPrimary : Colors.transparent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
