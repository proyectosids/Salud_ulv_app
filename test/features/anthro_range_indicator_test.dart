// CAMBIO (indicadores): archivo nuevo. Estado, escala y descripción de
// AnthroRangeIndicator.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/evaluate_anthro.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/anthro_range_indicator.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/value_range.dart';

({num min, num max}) _menRange(String key) =>
    (min: AnthroMetrics.men[key]!.min, max: AnthroMetrics.men[key]!.max);

Future<void> _pump(WidgetTester tester, String key, double value) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  return tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        extensions: const [AppColors.light, AppSpacing.standard],
      ),
      home: Scaffold(
        body: AnthroRangeIndicator(
          metricKey: key,
          value: value,
          range: _menRange(key),
        ),
      ),
    ),
  );
}

class _Session implements ICurrentUserSession {
  @override
  Future<String?> getCurrentUserUUID() async => 'u';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Anthro implements IAnthropometricLocalRepo {
  @override
  Future<Anthropometrics?> getById(String userUUID, String id) async =>
      Anthropometrics(height: 170, weight: 55, bmi: 19, smm: 0);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Member implements IMemberLocalRepo {
  @override
  Future<String?> getGender(String userUUID) async => 'female';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('sin datos avanzados da los rangos según el sexo, sin alertas', () async {
    final (ranges, alerts) = await EvalAnthroUseCase(
      _Anthro(),
      _Session(),
      _Member(),
    ).execute('r');

    expect(ranges!['IMC']!.min, AnthroMetrics.women['IMC']!.min);
    expect(alerts, isNull);
  });

  test('los límites del rango cuentan como normales', () {
    const range = (min: 20, max: 30);

    expect(anthroLevel(19.9, range), AnthroLevel.low);
    expect(anthroLevel(20, range), AnthroLevel.normal);
    expect(anthroLevel(30, range), AnthroLevel.normal);
    expect(anthroLevel(30.1, range), AnthroLevel.high);
  });

  testWidgets('cada dato muestra título, estado, descripción y referencia', (
    tester,
  ) async {
    for (final key in AnthroMetrics.men.keys) {
      final metric = AnthroMetrics.men[key]!;
      await _pump(tester, key, (metric.min + metric.max) / 2);

      expect(find.text(metric.title), findsOneWidget, reason: key);
      expect(find.text('En rango'), findsOneWidget, reason: key);
      expect(
        find.textContaining(
          'Rango de referencia: ${metric.min} a ${metric.max}',
          findRichText: true,
        ),
        findsOneWidget,
        reason: key,
      );
      expect(tester.takeException(), isNull, reason: key);
    }
  });

  testWidgets('fuera de rango indica Bajo o Alto', (tester) async {
    // "Bajo" y "Alto" ya aparecen bajo la barra: la píldora los repite.
    await _pump(tester, 'IMC', 17);
    expect(find.text('Bajo'), findsNWidgets(2));
    expect(find.text('En rango'), findsNothing);

    await _pump(tester, 'IMC', 34);
    expect(find.text('Alto'), findsNWidgets(2));
  });

  testWidgets('usa los límites de captura como escala', (tester) async {
    await _pump(tester, 'ICC', 0.86);

    final bar = tester.widget<ValueRangeIndicator>(
      find.byType(ValueRangeIndicator),
    );
    expect(bar.min, advancedAnthroRanges['ICC']!.min);
    expect(bar.max, advancedAnthroRanges['ICC']!.max);
    // El ICC necesita dos decimales.
    expect(find.text('0.86'), findsOneWidget);
  });
}
