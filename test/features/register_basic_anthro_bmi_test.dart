// Cálculo del IMC y selector automático/manual del registro básico.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/register_basic_anthro_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/ruler_picker.dart';

void main() {
  test('calculateBmi usa la altura en cm y redondea a un decimal', () {
    expect(calculateBmi(weightKg: 70, heightCm: 170), 24.2);
  });

  test('isBmiInRange respeta los límites 15 y 45', () {
    expect(isBmiInRange(14.9), isFalse);
    expect(isBmiInRange(15), isTrue);
    expect(isBmiInRange(45), isTrue);
    expect(isBmiInRange(45.1), isFalse);
  });

  for (final (name, isDark) in [('claro', false), ('oscuro', true)]) {
    testWidgets('paso IMC alterna entre automático y manual ($name)', (
      tester,
    ) async {
      final theme = isDark ? AppTheme.dark : AppTheme.light;
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(theme: theme, home: const RegisterBasicAnthroPage()),
      );
      for (var step = 0; step < 2; step++) {
        await tester.tap(find.text('Continuar'));
        await tester.pumpAndSettle();
      }

      expect(find.text('24.2 kg/m2'), findsOneWidget);
      expect(find.byType(NumericRulerPicker), findsNothing);

      await tester.tap(find.text('Manual'));
      await tester.pumpAndSettle();
      expect(find.byType(NumericRulerPicker), findsOneWidget);
      expect(find.text('22 kg/m2'), findsOneWidget);

      await tester.tap(find.text('Automático'));
      await tester.pumpAndSettle();
      expect(find.text('24.2 kg/m2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
