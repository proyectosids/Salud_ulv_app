import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/stepper.dart';

// El texto del botón principal del stepper debe leerse en los dos temas
// (WCAG: contraste mínimo 4.5 para texto normal).

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

Widget _app(Brightness brightness, {bool isLoading = false}) {
  final dark = brightness == Brightness.dark;
  return MaterialApp(
    theme: ThemeData(
      brightness: brightness,
      extensions: [
        dark ? AppColors.dark : AppColors.light,
        AppSpacing.standard,
        AppFonts.standard,
        AppIconSizes.standard,
        dark ? AppShadows.dark : AppShadows.standard,
      ],
    ),
    home: Scaffold(
      body: CustomStepper(
        currentStep: 0,
        stepTitles: const ['Uno', 'Dos'],
        stepContent: const SizedBox.shrink(),
        isLoading: isLoading,
        onContinue: () {},
        onCancel: () {},
      ),
    ),
  );
}

void main() {
  for (final brightness in Brightness.values) {
    final colors = brightness == Brightness.dark
        ? AppColors.dark
        : AppColors.light;

    testWidgets('el botón principal se lee en tema ${brightness.name}', (
      tester,
    ) async {
      await tester.pumpWidget(_app(brightness));

      final label = tester.widget<Text>(find.text('Continuar'));
      expect(
        _contrast(label.style!.color!, colors.tertiary),
        greaterThanOrEqualTo(4.5),
      );
    });

    testWidgets('el indicador de carga se ve en tema ${brightness.name}', (
      tester,
    ) async {
      await tester.pumpWidget(_app(brightness, isLoading: true));

      final spinner = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(
        _contrast(spinner.color!, colors.tertiary),
        greaterThanOrEqualTo(4.5),
      );
    });
  }
}
