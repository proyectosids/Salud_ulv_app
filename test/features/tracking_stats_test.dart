import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart'; // UC-208
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/exercise_traker_widgets.dart';

import '../helpers/fake_exercise_goals.dart'; // UC-208

// UC-203 · estadísticas en vivo de la pantalla de seguimiento: calorías para
// todas las actividades y cadencia solo donde se cuentan pasos.

class _FakeUseCase implements IExerciseTrackUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePermissions implements IExercisePermissionService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Bloc que deja emitir estados a mano (emit es protegido).
class _TestBloc extends ExerciseTrackingBloc {
  _TestBloc()
    : super(
        usecases: {for (final t in ExerciseType.values) t: _FakeUseCase()},
        permissionService: _FakePermissions(),
      );

  void push(ExerciseTrackingState state) => emit(state);
}

Widget _app(_TestBloc bloc) {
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
    home: Scaffold(
      // UC-208: la hoja muestra la meta, así que necesita el bloc de metas.
      body: MultiBlocProvider(
        providers: [
          BlocProvider<ExerciseTrackingBloc>.value(value: bloc),
          BlocProvider<ExerciseGoalsBloc>(create: (_) => goalsBlocWith()),
        ],
        child: const SingleChildScrollView(child: TrackingMetricsCard()),
      ),
    ),
  );
}

void main() {
  late _TestBloc bloc;

  setUp(() => bloc = _TestBloc());
  tearDown(() => bloc.close());

  Future<void> show(WidgetTester tester, ExerciseTrackingState state) async {
    await tester.pumpWidget(_app(bloc));
    bloc.push(state);
    await tester.pump();
  }

  testWidgets('caminata muestra distancia, pasos, calorías y cadencia', (
    tester,
  ) async {
    await show(
      tester,
      const TrackingExercise(
        selectedType: ExerciseType.walk,
        timeElapsed: Duration(minutes: 25),
        distance: 3400,
        steps: 4210,
        caloriesBurned: 209.6,
        cadence: 112.3,
      ),
    );

    for (final label in ['Distancia', 'Pasos', 'Calorías', 'Cadencia']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('4210'), findsOneWidget);
    expect(find.text('210 kcal'), findsOneWidget);
    expect(find.text('112 ppm'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('running muestra calorías y cadencia (ya expone pasos)', (
    tester,
  ) async {
    await show(
      tester,
      const TrackingExercise(
        selectedType: ExerciseType.running,
        timeElapsed: Duration(minutes: 20),
        distance: 4000,
        speed: 3,
        steps: 3200,
        caloriesBurned: 300,
        cadence: 160,
      ),
    );

    expect(find.text('Ritmo'), findsOneWidget);
    expect(find.text('Calorías'), findsOneWidget);
    expect(find.text('Cadencia'), findsOneWidget);
    expect(find.text('160 ppm'), findsOneWidget);
  });

  testWidgets('ciclismo muestra calorías pero no cadencia', (tester) async {
    await show(
      tester,
      const TrackingExercise(
        selectedType: ExerciseType.cycling,
        timeElapsed: Duration(minutes: 40),
        distance: 12000,
        speed: 5,
        caloriesBurned: 420,
      ),
    );

    expect(find.text('Velocidad'), findsOneWidget);
    expect(find.text('Calorías'), findsOneWidget);
    expect(find.text('420 kcal'), findsOneWidget);
    expect(find.text('Cadencia'), findsNothing);
  });

  testWidgets('sin cadencia confiable (primeros segundos) muestra --', (
    tester,
  ) async {
    await show(
      tester,
      const TrackingExercise(
        selectedType: ExerciseType.walk,
        timeElapsed: Duration(seconds: 4),
        distance: 5,
        steps: 6,
        caloriesBurned: 0.3,
      ),
    );

    expect(find.text('Cadencia'), findsOneWidget);
    expect(find.text('--'), findsWidgets);
    expect(find.textContaining('ppm'), findsNothing);
  });

  testWidgets('antes de empezar no hay datos pero no se rompe', (tester) async {
    await show(tester, const ExerciseInitial(selectedType: ExerciseType.walk));

    expect(find.text('Calorías'), findsOneWidget);
    expect(find.text('Cadencia'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('en pausa conserva calorías y cadencia', (tester) async {
    await show(
      tester,
      const ExercisePaused(
        selectedType: ExerciseType.walk,
        timeElapsed: Duration(minutes: 10),
        distance: 1000,
        steps: 1200,
        caloriesBurned: 55,
        cadence: 120,
      ),
    );

    expect(find.text('55 kcal'), findsOneWidget);
    expect(find.text('120 ppm'), findsOneWidget);
  });

  // UC-202 · pausa automática por falta de movimiento
  testWidgets('pausa por inactividad muestra el aviso y que se reanuda sola', (
    tester,
  ) async {
    await show(
      tester,
      const ExercisePaused(
        selectedType: ExerciseType.walk,
        timeElapsed: Duration(minutes: 12),
        pausedForInactivity: true,
      ),
    );

    expect(
      find.textContaining('En pausa por falta de movimiento'),
      findsOneWidget,
    );
    // La línea de estado se quitó; el aviso de pausa automática sigue.
    expect(find.textContaining('Pausa automática'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la pausa de la persona no muestra el aviso', (tester) async {
    await show(
      tester,
      const ExercisePaused(
        selectedType: ExerciseType.walk,
        timeElapsed: Duration(minutes: 12),
      ),
    );

    expect(find.textContaining('falta de movimiento'), findsNothing);
    expect(find.textContaining('Pausado'), findsNothing);
  });
}
