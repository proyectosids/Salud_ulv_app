import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics_comparison.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/comparison_charts.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/comparison_tiles.dart';

// UC-303 · los widgets de comparación se dibujan sin errores (ni desbordes)
// en tema claro y oscuro y en un ancho de teléfono pequeño.
//
// No se usa AppTheme porque inicializa google_fonts (descarga de red); se
// arma un ThemeData con las mismas extensiones.

ThemeData _theme(Brightness brightness) {
  final isLight = brightness == Brightness.light;
  return ThemeData(
    brightness: brightness,
    extensions: [
      isLight ? AppColors.light : AppColors.dark,
      AppSpacing.standard,
      AppFonts.standard,
      AppIconSizes.standard,
      isLight ? AppShadows.standard : AppShadows.dark,
    ],
  );
}

Widget _harness(Brightness brightness, Widget child, {double width = 320}) {
  return MaterialApp(
    theme: _theme(brightness),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          child: SingleChildScrollView(child: child),
        ),
      ),
    ),
  );
}

const _weightLoss = AnthroMetricComparison(
  key: 'Peso',
  title: 'Peso',
  shortTitle: 'Peso',
  unit: 'kg',
  previousValue: 80,
  currentValue: 72,
);

void main() {
  for (final brightness in Brightness.values) {
    group('tema ${brightness.name}', () {
      testWidgets('tarjeta de métrica muestra valores, cambio y porcentaje', (
        tester,
      ) async {
        await tester.pumpWidget(
          _harness(
            brightness,
            const AnthroMetricComparisonCard(metric: _weightLoss),
          ),
        );

        expect(find.text('Peso'), findsOneWidget);
        expect(find.text('80.0 kg'), findsOneWidget);
        expect(find.text('72.0 kg'), findsOneWidget);
        expect(find.text('−10.0%'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('resumen de tendencias muestra los tres conteos', (
        tester,
      ) async {
        await tester.pumpWidget(
          _harness(
            brightness,
            const TrendSummaryRow(increased: 3, decreased: 2, unchanged: 1),
          ),
        );

        expect(find.text('3'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(find.text('1'), findsOneWidget);
        expect(find.text('Disminuyeron'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('gráficas se dibujan con valores positivos y negativos', (
        tester,
      ) async {
        await tester.pumpWidget(
          _harness(
            brightness,
            Column(
              children: const [
                PercentChangeBarChart(
                  bars: [
                    PercentChangeBar(label: 'Peso', percentage: -10),
                    PercentChangeBar(label: 'SMM', percentage: 4.5),
                    PercentChangeBar(label: 'ICC', percentage: 0),
                  ],
                ),
                ComparisonBarChart(
                  previousLabel: 'Anterior',
                  currentLabel: 'Reciente',
                  unit: 'kg',
                  groups: [
                    ComparisonBarGroup(
                      label: 'Peso',
                      previousValue: 80,
                      currentValue: 72,
                    ),
                    ComparisonBarGroup(
                      label: 'SMM',
                      previousValue: 33,
                      currentValue: 35,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Anterior'), findsOneWidget);
        expect(find.text('Reciente'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('gráficas con todo en cero no fallan', (tester) async {
    await tester.pumpWidget(
      _harness(
        Brightness.light,
        Column(
          children: const [
            PercentChangeBarChart(
              bars: [PercentChangeBar(label: 'Peso', percentage: 0)],
            ),
            ComparisonBarChart(
              previousLabel: 'Anterior',
              currentLabel: 'Reciente',
              groups: [
                ComparisonBarGroup(
                  label: 'Peso',
                  previousValue: 0,
                  currentValue: 0,
                ),
              ],
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('insignia sin porcentaje definido muestra N/D', (tester) async {
    await tester.pumpWidget(
      _harness(
        Brightness.light,
        const TrendBadge(trend: AnthroTrend.increased, percentageChange: null),
      ),
    );

    expect(find.text('N/D'), findsOneWidget);
  });
}
