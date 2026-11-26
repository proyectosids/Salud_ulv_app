import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics_comparison.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics_history.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/get_history_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/anthro_full_list_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/anthro_history_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/graphs.dart';

import '../helpers/fake_exercise_goals.dart';

// UC-304 · cálculo del historial y pantalla, con repositorio falso (sin base
// de datos).

class _FakeRepo implements IAnthropometricLocalRepo {
  _FakeRepo(this.data);

  final List<Anthropometrics> data;

  @override
  Future<List<Anthropometrics>?> getAll(String userUUID) async =>
      data.isEmpty ? null : data;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Anthropometrics _record(
  String id,
  DateTime at,
  double weight, {
  bool advanced = false,
  double fatMass = 10,
}) => Anthropometrics(
  anthropometricID: id,
  userID: 'user',
  height: 170,
  weight: weight,
  bmi: calculateBmi(weightKg: weight, heightCm: 170),
  smm: advanced ? 30 : 0,
  fatMass: advanced ? fatMass : 0,
  bodyFatPercentage: advanced ? 22 : 0,
  whr: advanced ? 0.85 : 0,
  registeredAt: at,
);

// Jueves 26 de noviembre de 2026.
final _now = DateTime(2026, 11, 26, 18);

final _records = [
  _record('old', DateTime(2025, 12, 10, 8), 80),
  _record('mar', DateTime(2026, 3, 5, 9), 76, advanced: true, fatMass: 12),
  _record('nov1', DateTime(2026, 11, 2, 7), 74, advanced: true, fatMass: 0),
  _record('nov2', DateTime(2026, 11, 24, 7), 72),
];

GetAnthroHistoryUsecase _useCase(List<Anthropometrics> data) =>
    GetAnthroHistoryUsecase(
      _FakeRepo(data),
      FakeGoalUserSession('user'),
      now: () => _now,
    );

AnthroSeries _series(AnthroHistory history, String key) =>
    history.series.singleWhere((s) => s.attribute.key == key);

Widget _app(List<Anthropometrics> records, {List<String>? opened}) =>
    MaterialApp(
      theme: ThemeData(
        extensions: const [
          AppColors.light,
          AppSpacing.standard,
          AppFonts.standard,
          AppIconSizes.standard,
          AppShadows.dark,
        ],
      ),
      home: BlocProvider(
        create: (_) => AnthroHistoryBloc(historyUsecase: _useCase(records)),
        child: AnthroFullHistoryView(
          progressPageBuilder: (id) {
            opened?.add(id);
            return Scaffold(body: Text('progreso $id'));
          },
        ),
      ),
    );

void main() {
  group('historial', () {
    test('todo: compara el primer y el último registro', () async {
      final history = (await _useCase(
        _records,
      ).execute(AnthroHistoryPeriod.all))!;

      expect(history.records.map((r) => r.anthropometricID), [
        'nov2',
        'nov1',
        'mar',
        'old',
      ]);
      expect(history.startDate, DateTime(2025, 12, 10));
      expect(history.endDate, DateTime(2026, 11, 24));

      final weight = _series(history, 'Peso').change!;
      expect(weight.trend, AnthroTrend.decreased);
      expect(weight.percentageChange, closeTo(-10, 0.001));
    });

    test('los avanzados ignoran registros básicos y aceptan masa grasa 0',
        () async {
      final history = (await _useCase(
        _records,
      ).execute(AnthroHistoryPeriod.all))!;

      expect(_series(history, 'Masa grasa').values, [12, 0]);
      expect(_series(history, 'ICC').points, hasLength(2));
    });

    test('mes y año acotan las gráficas, no el listado', () async {
      final month = (await _useCase(
        _records,
      ).execute(AnthroHistoryPeriod.month))!;
      final year = (await _useCase(
        _records,
      ).execute(AnthroHistoryPeriod.year))!;

      expect(month.periodRecordCount, 2);
      expect(month.endDate, DateTime(2026, 11, 30));
      // Un solo valor avanzado en el mes: no hay con qué comparar.
      expect(_series(month, 'ICC').change, isNull);
      expect(year.periodRecordCount, 3);
      expect(month.records, hasLength(4));
    });

    test('descarta registros incompletos; sin válidos es null', () async {
      final invalid = Anthropometrics(
        anthropometricID: 'x',
        height: 170,
        weight: 0,
        bmi: 0,
        registeredAt: _now,
      );

      expect(
        await _useCase([invalid]).execute(AnthroHistoryPeriod.all),
        isNull,
      );
      expect(await _useCase([]).execute(AnthroHistoryPeriod.all), isNull);
    });
  });

  group('pantalla', () {
    testWidgets('gráficas, periodos y listado con básicos y avanzados', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 12000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_app(_records));
      await tester.pumpAndSettle();

      expect(find.text('Historial · Antropometría'), findsOneWidget);
      expect(find.text('Cambios · Básicos'), findsOneWidget);
      expect(find.text('Cambios · Avanzados'), findsOneWidget);
      expect(find.text('−10.0%'), findsWidgets);

      CustomDataChart chart() =>
          tester.widget<CustomDataChart>(find.byType(CustomDataChart));
      for (final (label, type) in [
        ('Barras', ChartType.bar),
        ('Histograma', ChartType.histogram),
        ('Líneas', ChartType.line),
      ]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(chart().type, type);
      }

      // Cada dato se puede graficar, también los menores a 1.
      for (final label in ['IMC', 'Altura', 'Músculo', '% grasa', 'ICC']) {
        await tester.tap(find.text(label).first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(chart().values, [0.85, 0.85]);

      await tester.tap(find.text('Mes'));
      await tester.pumpAndSettle();
      expect(find.text('2 registros'), findsOneWidget);

      await tester.tap(find.text('Registros'));
      await tester.pumpAndSettle();
      expect(find.byType(AnthroHistoryCard), findsNWidgets(4));
      expect(find.text('2 Registros'), findsOneWidget);
      expect(find.text('Básico'), findsNWidgets(2));
      expect(find.text('Avanzado'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('en un teléfono angosto no se desborda y abre el registro', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(960, 2000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final opened = <String>[];

      await tester.pumpWidget(_app(_records, opened: opened));
      await tester.pumpAndSettle();
      for (final period in ['Mes', 'Año', 'Todo']) {
        await tester.tap(find.text(period));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await tester.tap(find.text('Registros'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('nov2')));
      await tester.pumpAndSettle();

      expect(opened.toSet(), {'nov2'});
      expect(find.text('progreso nov2'), findsOneWidget);
    });

    testWidgets('sin registros muestra la pantalla informativa', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_app([]));
      await tester.pumpAndSettle();

      expect(find.text('Agregar datos'), findsOneWidget);
    });
  });
}
