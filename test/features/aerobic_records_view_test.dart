import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart'; // UC-208
import 'package:salud_ulv_app/src/core/models/exercise_samples.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart'; // UC-208
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/aerobic_records_view.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';

import '../helpers/fake_exercise_goals.dart'; // UC-208

// UC-203 · lógica real de la pantalla "Actividad" de caminata, running y
// ciclismo,
// con casos de uso falsos (sin base de datos).
//
// Las muestras de prueba no traen coordenadas GPS, así que la tarjeta de ruta
// muestra su aviso y no se carga el mapa (que necesita red y .env).

class _FakeAllUseCase implements IGetAllExerciseUseCase {
  _FakeAllUseCase(this.data);

  final List<IPhysicalActivity>? data;

  @override
  Future<List<IPhysicalActivity>?> execute() async => data;
}

class _FakeSamplesUseCase implements IGetSamplesUseCase {
  _FakeSamplesUseCase(this.data);

  final List<IActivitySample>? data;

  @override
  Future<List<IActivitySample>?> execute(String activityID) async => data;
}

Running _run(String id, DateTime at, {double distance = 3400}) => Running(
  activityID: id,
  userUUID: 'user',
  duration: const Duration(minutes: 25, seconds: 2),
  caloriesBurned: 155.4,
  registeredAt: at,
  distance: distance,
  avgPace: 7.5,
  elevationGain: 45,
  avgCadence: 160,
  speed: 4.2,
  avgSpeed: 3,
);

Cycling _ride(String id, DateTime at) => Cycling(
  activityID: id,
  userUUID: 'user',
  duration: const Duration(minutes: 40),
  caloriesBurned: 300,
  registeredAt: at,
  distance: 12000,
  avgPace: 3.3,
  elevationGain: 80,
  avgCadence: 0,
  avgSpeed: 5,
);

Walk _walk(String id, DateTime at) => Walk(
  activityID: id,
  userUUID: 'user',
  duration: const Duration(minutes: 30),
  caloriesBurned: 120,
  registeredAt: at,
  distance: 1800,
  avgPace: 16,
  elevationGain: 12,
  avgCadence: 100,
  steps: 2283,
  avgSteps: 76,
);

List<IActivitySample> _samples(String id) => [
  for (var i = 0; i < 4; i++)
    RunningActivitySample(
      activityID: id,
      timestampMs: Duration(seconds: i * 5),
      distance: i * 10.0,
      speed: 2.0 + i,
      pace: 6.0 + i,
      elevation: 10.0 + i,
      cadence: 2.5,
    ),
];

Widget _app({
  required List<IPhysicalActivity>? records,
  required List<IActivitySample>? samples,
  Widget? view,
}) {
  return MaterialApp(
    theme: ThemeData(
      brightness: Brightness.dark,
      extensions: const [
        AppColors.dark,
        AppSpacing.standard,
        AppFonts.standard,
        AppIconSizes.standard,
        AppShadows.dark,
      ],
    ),
    home: MultiBlocProvider(
      providers: [
        // UC-208: la pantalla lee la meta del anillo de las metas de la persona.
        BlocProvider<ExerciseGoalsBloc>(create: (_) => goalsBlocWith()),
        BlocProvider(
          create: (_) =>
              ExerciseGetAllBLoc(allExerciseUseCase: _FakeAllUseCase(records)),
        ),
        BlocProvider(
          create: (_) => ExerciseGetSamplesBLoc(
            getRecentSamplesUseCase: _FakeSamplesUseCase(samples),
          ),
        ),
      ],
      child:
          view ??
          AerobicRecordsView<Running>(
            categoryID: ExerciseCategoryIds.running,
            title: 'Running',
            averageSpeedOf: (running) => running.avgSpeed,
          ),
    ),
  );
}

// CAMBIO: EmptyExercisePage ya no muestra "Agregue más registros para ver
// datos"; las pruebas reconocen la pantalla sin registros por su encabezado.
const _emptyMessage =
    '¡Realiza actividades físicas para llevar un progreso e historial!';

void main() {
  final older = DateTime(2026, 10, 20, 9, 30);
  final newer = DateTime(2026, 10, 26, 10, 53);

  testWidgets('muestra las tres tarjetas con los datos del registro', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(records: [_run('a', newer)], samples: _samples('a')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Running'), findsOneWidget); // título recibido
    expect(find.text('Resumen'), findsOneWidget);
    expect(find.text('Ruta recorrida'), findsOneWidget);
    expect(find.text('Estadísticas'), findsOneWidget);
    expect(find.text('Registro 1 de 1'), findsOneWidget);
    expect(find.text('Has recorrido'), findsOneWidget);
    expect(find.text('3.40 km'), findsWidgets);
    expect(find.text('10.8 km/h'), findsWidgets); // 3 m/s
    expect(find.text('7:30 /km'), findsOneWidget);
    // Sin coordenadas GPS válidas: aviso en vez de mapa.
    expect(
      find.text('Esta actividad no contiene puntos GPS válidos'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('"Compartir actividad" abre la imagen de este registro', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(records: [_run('a', newer)], samples: _samples('a')),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Compartir actividad'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compartir actividad'));
    // Sin pumpAndSettle: la foto carga con un indicador que no se detiene.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Abierta desde el progreso: con "atrás", sin "Continuar".
    expect(find.text('Compartir'), findsOneWidget);
    expect(find.byTooltip('Descargar'), findsOneWidget);
    expect(find.text('Continuar'), findsNothing);
    expect(find.text('Running · 26 Octubre 2026'), findsOneWidget);
    expect(find.text('3.40 km'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('running ofrece cadencia', (tester) async {
    await tester.pumpWidget(
      _app(records: [_run('a', newer)], samples: _samples('a')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cadencia'), findsWidgets);
  });

  // Prueba aparte: cada página crea sus propios BLoCs, por eso no se reutiliza
  // el árbol de la prueba de running (conservaría sus datos de tipo Running).
  testWidgets('ciclismo no ofrece cadencia', (tester) async {
    await tester.pumpWidget(
      _app(
        records: [_ride('c', newer)],
        samples: _samples('c'),
        view: AerobicRecordsView<Cycling>(
          categoryID: ExerciseCategoryIds.cycling,
          showCadence: false,
          title: 'Ciclismo',
          averageSpeedOf: (cycling) => cycling.avgSpeed,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cadencia'), findsNothing);
    expect(find.text('Velocidad'), findsWidgets);
    expect(find.text('18.0 km/h'), findsWidgets); // 5 m/s
    expect(find.text('12.00 km'), findsWidgets);
  });

  testWidgets('caminata muestra pasos en lugar de velocidad', (tester) async {
    await tester.pumpWidget(
      _app(
        records: [_walk('w', newer)],
        samples: _samples('w'),
        view: AerobicRecordsView<Walk>(
          categoryID: ExerciseCategoryIds.walk,
          title: 'Caminatas',
          stepsOf: (walk) => walk.steps,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Caminatas'), findsOneWidget);
    expect(find.text('Has completado'), findsOneWidget);
    expect(find.text('2283 pasos'), findsOneWidget);
    expect(find.text('1.80 km'), findsWidgets);
    expect(find.text('Pasos'), findsWidgets);
    expect(find.text('Cadencia'), findsWidgets);
    expect(find.text('Velocidad'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('abre en el registro más reciente y el paginador navega', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        records: [_run('old', older, distance: 1000), _run('new', newer)],
        samples: _samples('x'),
      ),
    );
    await tester.pumpAndSettle();

    // La lista llega de más antiguo a más reciente: abre en el último.
    expect(find.text('Registro 2 de 2'), findsOneWidget);
    expect(find.text('26 Octubre 2026'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Registro 1 de 2'), findsOneWidget);
    expect(find.text('20 Octubre 2026'), findsOneWidget);
    expect(find.text('1.00 km'), findsWidgets);
  });

  testWidgets('sin registros muestra la pantalla informativa', (
    tester,
  ) async {
    await tester.pumpWidget(_app(records: const [], samples: null));
    await tester.pumpAndSettle();

    expect(find.text(_emptyMessage), findsOneWidget);
    expect(find.text('Resumen'), findsNothing);
  });

  testWidgets('lista nula (sin sesión) no rompe la pantalla', (tester) async {
    await tester.pumpWidget(_app(records: null, samples: null));
    await tester.pumpAndSettle();

    expect(find.text(_emptyMessage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin muestras conserva resumen y paginador y avisa', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(records: [_run('a', newer)], samples: const []),
    );
    await tester.pumpAndSettle();

    // Antes el spinner no terminaba y se perdía el paginador.
    expect(find.text('Registro 1 de 1'), findsOneWidget);
    expect(find.text('Resumen'), findsOneWidget);
    expect(find.text('3.40 km'), findsWidgets);
    expect(
      find.text('Esta actividad no tiene datos registrados'),
      findsOneWidget, // tarjeta de estadísticas
    );
    expect(
      find.text('Esta actividad no contiene puntos GPS válidos'),
      findsOneWidget, // tarjeta de ruta
    );
    expect(tester.takeException(), isNull);
  });

  // UC-204: botón de historial y apertura en un registro elegido.
  testWidgets('abre en el registro pedido y ofrece el historial completo', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        records: [_run('a', older), _run('b', newer)],
        samples: _samples('a'),
        view: AerobicRecordsView<Running>(
          categoryID: ExerciseCategoryIds.running,
          title: 'Running',
          averageSpeedOf: (running) => running.avgSpeed,
          initialActivityID: 'a',
          historyBuilder: (_) => const Scaffold(body: Text('historial')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Registro 1 de 2'), findsOneWidget);
    await tester.tap(find.text('Historial completo'));
    await tester.pumpAndSettle();
    expect(find.text('historial'), findsOneWidget);
  });
}
