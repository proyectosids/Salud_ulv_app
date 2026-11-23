import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_metric_chart.dart';

// UC-203 · selector de dato de la gráfica (paso 6 del flujo).

Widget _harness(Brightness brightness, Widget child) {
  return MaterialApp(
    theme: ThemeData(
      brightness: brightness,
      extensions: [
        brightness == Brightness.light ? AppColors.light : AppColors.dark,
        AppSpacing.standard,
        AppFonts.standard,
        AppIconSizes.standard,
        AppShadows.standard,
      ],
    ),
    home: Scaffold(
      body: SizedBox(width: 340, child: SingleChildScrollView(child: child)),
    ),
  );
}

ActivityChartMetric _metric(String label, List<double?> values) {
  return ActivityChartMetric(
    label: label,
    unit: 'u',
    icon: Icons.speed,
    values: values,
    times: [for (var i = 0; i < values.length; i++) Duration(seconds: i * 5)],
  );
}

void main() {
  group('ActivityChartMetric', () {
    test('ignora muestras sin dato', () {
      final metric = _metric('Ritmo', [5, null, 6]);
      expect(metric.points, hasLength(2));
    });

    test('un dato todo en 0 o vacío no es graficable', () {
      expect(_metric('Cadencia', [0, 0, 0]).hasData, isFalse);
      expect(_metric('Cadencia', [null, null]).hasData, isFalse);
      expect(_metric('Ritmo', [0, 5]).hasData, isTrue);
    });
  });

  for (final brightness in Brightness.values) {
    group('ActivityMetricChart (${brightness.name})', () {
      testWidgets('solo ofrece chips de los datos que existen', (tester) async {
        await tester.pumpWidget(
          _harness(
            brightness,
            ActivityMetricChart(
              metrics: [
                _metric('Ritmo', [5, 6, 7]),
                _metric('Cadencia', [0, 0, 0]),
                _metric('Distancia', [10, 20, 30]),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ritmo'), findsOneWidget);
        expect(find.text('Distancia'), findsOneWidget);
        expect(find.text('Cadencia'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('al tocar un chip cambia el dato graficado', (tester) async {
        await tester.pumpWidget(
          _harness(
            brightness,
            ActivityMetricChart(
              metrics: [
                _metric('Ritmo', [5, 6, 7]),
                _metric('Distancia', [10, 20, 30]),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Ritmo seleccionado: promedio 6.0, máximo 7.0
        expect(find.text('6.0'), findsOneWidget);
        expect(find.text('7.0'), findsOneWidget);

        await tester.tap(find.text('Distancia'));
        await tester.pumpAndSettle();

        // Distancia: promedio 20.0, máximo 30.0
        expect(find.text('20.0'), findsOneWidget);
        expect(find.text('30.0'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('sin ningún dato graficable muestra un aviso', (tester) async {
    await tester.pumpWidget(
      _harness(
        Brightness.light,
        ActivityMetricChart(
          metrics: [
            _metric('Cadencia', [0, 0]),
          ],
        ),
      ),
    );

    expect(
      find.text('Esta actividad no tiene datos suficientes para graficar'),
      findsOneWidget,
    );
  });
}
