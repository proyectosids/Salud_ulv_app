import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/exercise_samples.dart';
import 'package:salud_ulv_app/src/core/models/exercise_summaries.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/excercise_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_summart.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/aerobic_full_history_view.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/exercise_list_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/graphs.dart';

import '../helpers/fake_exercise_goals.dart';

// UC-204 · sumatoria por periodo y pantalla de historial completo, con
// repositorio y casos de uso falsos (sin base de datos).

class _FakeRepo implements IExerciseLocalRepo {
  _FakeRepo(this.data);

  final List<IPhysicalActivity> data;

  @override
  Future<List<IPhysicalActivity>?> getAll(String userUUID) async => data;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAll implements IGetAllExerciseUseCase {
  _FakeAll(this.data);

  final List<IPhysicalActivity> data;

  @override
  Future<List<IPhysicalActivity>?> execute() async => data;
}

class _FakeSamples implements IGetSamplesUseCase {
  @override
  Future<List<IActivitySample>?> execute(String activityID) async => [];
}

Walk _walk(String id, DateTime at, {int steps = 1000, double pace = 10}) => Walk(
  activityID: id,
  userUUID: 'user',
  duration: const Duration(minutes: 29),
  caloriesBurned: 100,
  registeredAt: at,
  distance: 1500,
  avgPace: pace,
  elevationGain: 10,
  avgCadence: 100,
  steps: steps,
  avgSteps: 90,
);

// Jueves 26 de noviembre de 2026.
final _now = DateTime(2026, 11, 26, 18);

GetExerciseSummaryUseCase _useCase(List<IPhysicalActivity> data) =>
    GetExerciseSummaryUseCase(
      _FakeRepo(data),
      FakeGoalUserSession('user'),
      now: () => _now,
    );

final _records = <IPhysicalActivity>[
  _walk('sept', DateTime(2026, 9, 1, 7, 31), steps: 3290),
  _walk('prev', DateTime(2026, 11, 18, 7), steps: 2000),
  _walk('mon', DateTime(2026, 11, 23, 7), steps: 3000, pace: 0),
  _walk('wed', DateTime(2026, 11, 25, 14, 57), steps: 1000, pace: 12),
];

Widget _app(List<IPhysicalActivity> records, {List<String>? opened}) =>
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
      home: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) =>
                ExerciseGetAllBLoc(allExerciseUseCase: _FakeAll(records)),
          ),
          BlocProvider(
            create: (_) =>
                ExerciseSummaryBloc(getExerciseSummary: _useCase(records)),
          ),
          BlocProvider(
            create: (_) =>
                ExerciseRoutesBloc(getSamplesUseCase: _FakeSamples()),
          ),
        ],
        child: AerobicFullHistoryView<Walk>(
          title: 'Caminatas',
          progressPageBuilder: (id) {
            opened?.add(id);
            return Scaffold(body: Text('progreso $id'));
          },
        ),
      ),
    );

void main() {
  group('sumatoria por periodo', () {
    test('solo usa las actividades de la semana y compara con la previa',
        () async {
      final summary = (await _useCase(_records).execute(SummaryPeriod.week))!;

      expect(summary.recordCount, 2);
      expect(summary.metrics['Pasos']!.sum, 4000);
      expect(summary.previousMetrics['Pasos']!.sum, 2000);
      // El ritmo 0 es "sin dato": no entra en el promedio.
      // CAMBIO (ritmo): el promedio es tiempo total / distancia total, no la
      // media de los ritmos guardados (aquí 29 min entre 1.5 km).
      expect(summary.metrics['Ritmo']!.average, closeTo(29 / 1.5, 0.001));
      expect(summary.buckets, hasLength(7));
      expect(summary.buckets[0].values['Pasos'], 3000);
      expect(summary.buckets[2].values['Pasos'], 1000);
      expect(summary.samples['Pasos'], [3000, 1000]);
    });

    test('mes y año arman un tramo por día y por mes', () async {
      final month = (await _useCase(_records).execute(SummaryPeriod.month))!;
      final year = (await _useCase(_records).execute(SummaryPeriod.year))!;

      expect(month.recordCount, 3);
      expect(month.buckets, hasLength(30));
      expect(year.recordCount, 4);
      expect(year.buckets, hasLength(12));
      expect(year.buckets[8].values['Pasos'], 3290);
    });

    test('un periodo sin actividades queda vacío; sin registros es null',
        () async {
      final old = [_walk('old', DateTime(2025, 1, 1))];
      final summary = (await _useCase(old).execute(SummaryPeriod.week))!;

      expect(summary.recordCount, 0);
      expect(await _useCase([]).execute(SummaryPeriod.week), isNull);
    });
  });

  group('pantalla', () {
    testWidgets('separa la sumatoria y los registros en pestañas', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 9000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_app(_records));
      await tester.pumpAndSettle();

      expect(find.text('Historial · Caminatas'), findsOneWidget);
      expect(find.text('Progreso'), findsOneWidget);
      expect(find.text('Sumatoria'), findsOneWidget);
      expect(find.text('Totales'), findsOneWidget);
      expect(find.byType(ActivityHistoryCard), findsNothing);
      expect(find.text('100%'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
      // Barras, líneas e histograma.
      for (final (label, type) in [
        ('Líneas', ChartType.line),
        ('Histograma', ChartType.histogram),
        ('Barras', ChartType.bar),
      ]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(
          tester.widget<CustomDataChart>(find.byType(CustomDataChart)).type,
          type,
        );
      }

      await tester.tap(find.text('Año'));
      await tester.pumpAndSettle();
      expect(find.text('4 actividades'), findsOneWidget);

      // El periodo cambia el progreso, no la lista.
      await tester.tap(find.text('Registros'));
      await tester.pumpAndSettle();
      expect(find.text('noviembre 2026'), findsOneWidget);
      expect(find.text('3 Actividades'), findsOneWidget);
      expect(find.text('septiembre 2026'), findsOneWidget);
      expect(find.byType(ActivityHistoryCard), findsNWidgets(4));
      expect(find.text('Totales'), findsNothing);

      // Al volver se conserva el periodo elegido.
      await tester.tap(find.text('Sumatoria'));
      await tester.pumpAndSettle();
      expect(find.text('4 actividades'), findsOneWidget);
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
      for (final period in ['Mes', 'Año', 'Semana']) {
        await tester.tap(find.text(period));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await tester.tap(find.text('Registros'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('wed')));
      await tester.pumpAndSettle();

      expect(opened.toSet(), {'wed'}); // la más reciente va primero
      expect(find.text('progreso wed'), findsOneWidget);
    });

    testWidgets('sin registros muestra la pantalla informativa', (
      tester,
    ) async {
      await tester.pumpWidget(_app([]));
      await tester.pumpAndSettle();

      expect(
        find.text(
          '¡Realiza actividades físicas para llevar un progreso e historial!',
        ),
        findsOneWidget,
      );
    });
  });
}
