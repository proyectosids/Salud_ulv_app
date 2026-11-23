import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_cards.dart';

// UC-203 · tarjetas del diseño "Actividad": sin desbordes en un teléfono
// pequeño (320 px de ancho, el peor caso) en tema claro y oscuro.

Widget _harness(Brightness brightness, Widget child, {double width = 320}) {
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
      body: SizedBox(
        width: width,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  for (final brightness in Brightness.values) {
    group('tema ${brightness.name}', () {
      testWidgets('tarjeta Resumen muestra anillo, titular y filas', (
        tester,
      ) async {
        await tester.pumpWidget(
          _harness(
            brightness,
            const ActivitySectionCard(
              title: 'Resumen',
              child: ActivitySummaryContent(
                ringAmount: 7842,
                ringGoal: 10000,
                ringLabel: 'Pasos',
                headlineCaption: 'Has completado',
                headline: '2283 pasos',
                rows: [
                  (label: 'Tiempo', value: '25:02 min'),
                  (label: 'Distancia', value: '3.40 km'),
                  (label: 'Calorías', value: '55.4 kcal'),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Resumen'), findsOneWidget);
        expect(find.text('2283 pasos'), findsOneWidget);
        expect(find.text('25:02 min'), findsOneWidget);
        expect(find.text('55.4 kcal'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('cuadrícula de ruta acomoda 5 datos sin desbordar', (
        tester,
      ) async {
        await tester.pumpWidget(
          _harness(
            brightness,
            const ActivitySectionCard(
              title: 'Ruta recorrida',
              child: ActivityStatsGrid(
                stats: [
                  (label: 'Distancia', value: '6.80 km'),
                  (label: 'Ritmo', value: '12:34 /km'),
                  (label: 'Cadencia', value: '110 pasos/min'),
                  (label: 'Desnivel', value: '45 m'),
                  (label: 'Tiempo', value: '25:02 min'),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Ritmo'), findsOneWidget);
        expect(find.text('110 pasos/min'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }

  // El ancho del contenido de la tarjeta = width - 64 (padding de pantalla y
  // de tarjeta). 344 -> 280 (justo lado a lado), 424 -> 360 (telefono tipico).
  for (final width in [250.0, 344.0, 424.0]) {
    testWidgets('resumen sin desbordes con ancho $width', (tester) async {
      await tester.pumpWidget(
        _harness(
          Brightness.dark,
          const ActivitySectionCard(
            title: 'Resumen',
            child: ActivitySummaryContent(
              ringAmount: 7842,
              ringGoal: 10000,
              ringLabel: 'Pasos',
              headlineCaption: 'Has completado',
              headline: '2283 pasos',
              rows: [
                (label: 'Tiempo', value: '1:05:10 h'),
                (label: 'Distancia', value: '13.40 km'),
                (label: 'Calorías', value: '155.4 kcal'),
              ],
            ),
          ),
          width: width,
        ),
      );

      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('el anillo no se rompe con la meta superada', (tester) async {
    await tester.pumpWidget(
      _harness(
        Brightness.light,
        const ActivitySummaryContent(
          ringAmount: 15000,
          ringGoal: 10000,
          ringLabel: 'Pasos',
          headlineCaption: 'Has completado',
          headline: '15000 pasos',
          rows: [(label: 'Tiempo', value: '1:05:10 h')],
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}
