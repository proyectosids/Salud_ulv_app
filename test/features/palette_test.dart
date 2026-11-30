// Paletas de color (Perfil > Apariencia > Paleta de colores).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/palette_section.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/main_nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

List<Color> _fixed(AppColors c) => [
  c.background,
  c.surface,
  c.textPrimary,
  c.textSecondary,
  c.textAlt,
  c.success,
  c.warning,
  c.low,
  c.danger,
  c.border,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('las paletas solo cambian los seis colores de acento', () {
    for (final palette in AppPalette.values) {
      expect(_fixed(palette.light), _fixed(AppColors.light));
      expect(_fixed(palette.dark), _fixed(AppColors.dark));
    }
    expect(AppPalette.original.light, same(AppColors.light));
    expect(AppPalette.original.dark, same(AppColors.dark));
  });

  test('las paletas pastel se leen en claro y en oscuro', () {
    for (final palette in AppPalette.values) {
      if (palette == AppPalette.original) continue;

      for (final c in [palette.light, palette.dark]) {
        final pairs = {
          'secondary/surface': (c.secondary, c.surface),
          'textAlt/secondary': (c.textAlt, c.secondary),
          'tertiary/surface': (c.tertiary, c.surface),
          'textAlt/tertiary': (c.textAlt, c.tertiary),
          'onTertiary/tertiary': (c.onTertiary, c.tertiary),
          'textPrimary/primary': (c.textPrimary, c.primary),
          'onSecondary/primary': (c.onSecondary, c.primary),
        };
        for (final entry in pairs.entries) {
          expect(
            _contrast(entry.value.$1, entry.value.$2),
            greaterThanOrEqualTo(4.5),
            reason: '${palette.label}: ${entry.key}',
          );
        }
      }
    }
  });

  test('los toques suaves se leen en todas las paletas', () {
    for (final palette in AppPalette.values) {
      for (final c in [palette.light, palette.dark]) {
        final pairs = {
          'softFill': (c.onSoftFill, c.softFill),
          'softFillAlt': (c.onSoftFill, c.softFillAlt),
          'softFillMid': (c.onSoftFill, c.softFillMid),
          'textPrimary/softFill': (c.textPrimary, c.softFill),
          'softTitle/surface': (c.softTitle, c.surface),
        };
        for (final entry in pairs.entries) {
          expect(
            _contrast(entry.value.$1, entry.value.$2),
            greaterThanOrEqualTo(4.5),
            reason: '${palette.label}: ${entry.key}',
          );
        }
      }
    }
  });

  test('con la paleta original los textos ya usados no cambian', () {
    const light = AppColors.light;
    const dark = AppColors.dark;

    // Diálogos y selector de fecha.
    expect(
      light.readableOn(light.secondary, preferred: light.textAlt),
      light.textAlt,
    );
    expect(
      dark.readableOn(dark.secondary, preferred: dark.textPrimary),
      dark.textPrimary,
    );
    // Botones de control del recorrido.
    for (final c in [light, dark]) {
      expect(
        c.readableOn(
          c.secondary,
          preferred: c.textPrimary,
          minContrast: 4.5,
        ),
        c.textPrimary,
      );
    }
  });

  test('guarda la paleta y la restaura', () async {
    SharedPreferences.setMockInitialValues({});
    final controller = ThemeController();
    await controller.load();
    expect(controller.palette, AppPalette.original);

    await controller.setPalette(AppPalette.violet);
    final restored = ThemeController();
    await restored.load();

    expect(restored.palette, AppPalette.violet);
    expect(restored.mode, ThemeMode.system);
  });

  test('una paleta guardada que no existe vuelve a la original', () async {
    SharedPreferences.setMockInitialValues({'theme_palette_v1': 'neon'});
    final controller = ThemeController();
    await controller.load();

    expect(controller.palette, AppPalette.original);
  });

  for (final brightness in Brightness.values) {
    testWidgets('la pestaña seleccionada toma el color (${brightness.name})', (
      tester,
    ) async {
      for (final palette in AppPalette.values) {
        final colors = palette.colorsFor(brightness);
        await tester.pumpWidget(
          MaterialApp(
            theme: brightness == Brightness.dark
                ? AppTheme.darkFor(palette)
                : AppTheme.lightFor(palette),
            home: Scaffold(
              body: MainNavBar(
                entries: const [
                  RoleTab(
                    page: SizedBox(),
                    defaultIcon: Icons.home_outlined,
                    filledIcon: Icons.home,
                    label: 'Inicio',
                  ),
                ],
                selectedIndex: 0,
                onSelected: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final pill = tester.widget<AnimatedContainer>(
          find.ancestor(
            of: find.text('Inicio'),
            matching: find.byType(AnimatedContainer),
          ),
        );
        final foreground = tester.widget<Icon>(find.byIcon(Icons.home)).color!;

        expect((pill.decoration! as BoxDecoration).color, colors.primary);
        expect(
          _contrast(foreground, colors.primary),
          greaterThanOrEqualTo(4.5),
          reason: '${palette.label} ${brightness.name}',
        );
      }
    });
  }

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('elegir en el panel cambia los colores (${mode.name})', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final controller = ThemeController();
      await controller.setMode(mode);

      await tester.pumpWidget(
        ThemeControllerScope(
          controller: controller,
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) => MaterialApp(
              theme: AppTheme.lightFor(controller.palette),
              darkTheme: AppTheme.darkFor(controller.palette),
              themeMode: controller.mode,
              home: const Scaffold(body: PaletteSelector()),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Paleta de colores'));
      await tester.pumpAndSettle();
      for (final palette in AppPalette.values) {
        expect(find.byKey(ValueKey('palette-${palette.id}')), findsOneWidget);
      }

      await tester.tap(find.byKey(const ValueKey('palette-pink')));
      await tester.pumpAndSettle();

      expect(controller.palette, AppPalette.pink);
      final context = tester.element(find.byType(PaletteSelector));
      expect(
        context.colors.secondary,
        mode == ThemeMode.dark
            ? AppPalette.pink.dark.secondary
            : AppPalette.pink.light.secondary,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
