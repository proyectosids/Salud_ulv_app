import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/core/models/exercise_goal.dart';
import 'package:salud_ulv_app/src/core/models/exercise_samples.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_preferences_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/auto_recording_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_exercise_goals.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/set_exercise_goal.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/walk_recording_mode_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_event.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/exercise_settings_section.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/aerobic_records_view.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/goal_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/exercise_traker_widgets.dart';

import '../helpers/fake_exercise_goals.dart';

// UC-208 · metas en pantalla: sección Perfil > Ejercicios (establecer y
// modificar), sesión activa y pantallas de progreso. Los blocs y widgets son los
// reales; el almacenamiento es en memoria.

ThemeData _theme() => ThemeData(
  brightness: Brightness.dark,
  extensions: const [
    AppColors.dark,
    AppSpacing.standard,
    AppFonts.standard,
    AppIconSizes.standard,
    AppShadows.dark,
  ],
);

// ───────────────────────── Perfil > Ejercicios ─────────────────────────

class _Preferences implements IExercisePreferencesRepo {
  @override
  Future<WalkRecordingMode> loadWalkRecordingMode() async =>
      WalkRecordingMode.manual;

  @override
  Future<void> saveWalkRecordingMode(WalkRecordingMode value) async {}
}

class _Permissions implements IAutoRecordingPermissionService {
  @override
  Future<AutoRecordingPermissionResult> requestForAutomatic() async =>
      const AutoRecordingPermissionResult.granted();

  @override
  Future<bool> openSettingsFor(AutoRecordingPermissionResult value) async =>
      true;
}

class _Recorder implements IAutoRecordable {
  @override
  bool get automaticRecordingEnabled => false;

  @override
  Future<bool> setAutomaticRecording(bool enabled) async => true;
}

void main() {
  group('Perfil > Ejercicios', () {
    late FakeExerciseGoalRepo repo;
    late ExerciseGoalsBloc goalsBloc;
    late WalkRecordingModeBloc modeBloc;

    Future<void> pumpSection(WidgetTester tester) async {
      repo = FakeExerciseGoalRepo();
      final session = FakeGoalUserSession('ana');
      goalsBloc = ExerciseGoalsBloc(
        getGoalsUseCase: GetExerciseGoalsUseCase(repo, session),
        setGoalUseCase: SetExerciseGoalUseCase(repo, session),
      )..add(const LoadExerciseGoalsEvent());
      modeBloc = WalkRecordingModeBloc(
        useCase: WalkRecordingModeUseCase(
          preferences: _Preferences(),
          permissions: _Permissions(),
          recorder: _Recorder(),
        ),
      )..add(LoadWalkRecordingModeEvent());

      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: Scaffold(
            body: MultiBlocProvider(
              providers: [
                BlocProvider<ExerciseGoalsBloc>.value(value: goalsBloc),
                BlocProvider<WalkRecordingModeBloc>.value(value: modeBloc),
              ],
              child: const SingleChildScrollView(
                child: ExerciseSettingsSection(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    tearDown(() async {
      await goalsBloc.close();
      await modeBloc.close();
    });

    testWidgets('junta registro de caminatas y metas bajo un solo título', (
      tester,
    ) async {
      await pumpSection(tester);

      expect(find.text('Ejercicios'), findsOneWidget);
      expect(find.text('Registro de caminatas'), findsOneWidget);
      expect(find.text('Meta de caminatas'), findsOneWidget);
      expect(find.text('Meta de running'), findsOneWidget);
      expect(find.text('Meta de ciclismo'), findsOneWidget);
    });

    testWidgets('sin metas propias muestra las predeterminadas', (
      tester,
    ) async {
      await pumpSection(tester);

      expect(find.text('4000 pasos · Predeterminada'), findsOneWidget);
      expect(find.text('3 km · Predeterminada'), findsOneWidget);
      expect(find.text('7 km · Predeterminada'), findsOneWidget);
    });

    testWidgets('establecer una meta la guarda y confirma', (tester) async {
      await pumpSection(tester);

      await tester.tap(find.text('Meta de caminatas'));
      await tester.pumpAndSettle();
      // El cuadro abre con la meta vigente.
      expect(find.widgetWithText(TextFormField, '4000'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), '6000');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(
        find.text('Meta de caminatas guardada: 6000 pasos'),
        findsOneWidget,
      ); // confirmación
      expect(find.text('6000 pasos'), findsOneWidget);
      expect(find.text('4000 pasos · Predeterminada'), findsNothing);
      expect(repo.rows['ana']![ExerciseCategoryIds.walk]!.target, 6000);
      // Las otras metas no cambian.
      expect(find.text('3 km · Predeterminada'), findsOneWidget);
    });

    testWidgets('se puede modificar en cualquier momento', (tester) async {
      await pumpSection(tester);

      for (final value in ['6000', '9000']) {
        await tester.tap(find.text('Meta de caminatas'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), value);
        await tester.tap(find.text('Guardar'));
        await tester.pumpAndSettle();
      }

      expect(find.text('9000 pasos'), findsOneWidget);
      expect(repo.rows['ana']!.length, 1);
      expect(repo.rows['ana']![ExerciseCategoryIds.walk]!.target, 9000);
    });

    testWidgets('kilómetros aceptan coma decimal', (tester) async {
      await pumpSection(tester);

      await tester.tap(find.text('Meta de running'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '2,5');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('2.5 km'), findsOneWidget);
      expect(repo.rows['ana']![ExerciseCategoryIds.running]!.target, 2.5);
    });

    testWidgets('un valor inválido muestra el motivo y no cierra ni guarda', (
      tester,
    ) async {
      await pumpSection(tester);

      await tester.tap(find.text('Meta de ciclismo'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '0');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.textContaining('La meta debe estar entre'), findsOneWidget);
      expect(find.byType(TextFormField), findsOneWidget); // sigue abierto
      expect(repo.rows, isEmpty);

      await tester.enterText(find.byType(TextFormField), 'abc');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Escribe un número válido.'), findsOneWidget);
      expect(repo.rows, isEmpty);
    });

    testWidgets('pasos con decimales se rechazan', (tester) async {
      await pumpSection(tester);

      await tester.tap(find.text('Meta de caminatas'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '4000.5');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(
        find.text('Los pasos deben ser un número entero.'),
        findsOneWidget,
      );
      expect(repo.rows, isEmpty);
    });

    testWidgets('cancelar cierra el cuadro sin guardar', (tester) async {
      await pumpSection(tester);

      await tester.tap(find.text('Meta de caminatas'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '8000');
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(find.byType(TextFormField), findsNothing);
      expect(find.text('4000 pasos · Predeterminada'), findsOneWidget);
      expect(repo.rows, isEmpty);
    });

    testWidgets('si el guardado falla avisa del error y deja la meta igual', (
      tester,
    ) async {
      await pumpSection(tester);
      repo.failOnSave = true;

      await tester.tap(find.text('Meta de caminatas'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '6000');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(
        find.text('No se pudo guardar la meta. Inténtalo de nuevo.'),
        findsOneWidget,
      );
      expect(find.text('4000 pasos · Predeterminada'), findsOneWidget);
      expect(find.textContaining('guardada'), findsNothing);
    });
  });

  // ───────────────────────── Sesión activa ─────────────────────────

  group('Sesión activa', () {
    Future<void> pumpSheet(
      WidgetTester tester,
      ExerciseTrackingState state, {
      ExerciseGoals? goals,
    }) async {
      final goalsBloc = goalsBlocWith(goals)
        ..add(const LoadExerciseGoalsEvent());
      final trackingBloc = _TestTrackingBloc();
      addTearDown(goalsBloc.close);
      addTearDown(trackingBloc.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: Scaffold(
            body: MultiBlocProvider(
              providers: [
                BlocProvider<ExerciseTrackingBloc>.value(value: trackingBloc),
                BlocProvider<ExerciseGoalsBloc>.value(value: goalsBloc),
              ],
              child: const SingleChildScrollView(child: TrackingMetricsCard()),
            ),
          ),
        ),
      );
      trackingBloc.push(state);
      await tester.pumpAndSettle();
    }

    testWidgets('sin actividad muestra la meta predeterminada en 0 %', (
      tester,
    ) async {
      await pumpSheet(
        tester,
        const ExerciseInitial(selectedType: ExerciseType.walk),
      );

      expect(find.text('Meta: 4000 pasos'), findsOneWidget);
      expect(find.text('0 pasos · 0%'), findsOneWidget);
    });

    testWidgets('caminata: avance en pasos hacia la meta del usuario', (
      tester,
    ) async {
      await pumpSheet(
        tester,
        const TrackingExercise(
          selectedType: ExerciseType.walk,
          timeElapsed: Duration(minutes: 10),
          steps: 2500,
        ),
        goals: ExerciseGoals.defaults().withTarget(
          ExerciseCategoryIds.walk,
          5000,
        ),
      );

      expect(find.text('Meta: 5000 pasos'), findsOneWidget);
      expect(find.text('2500 pasos · 50%'), findsOneWidget);
      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.value, 0.5);
    });

    testWidgets('running: avance en kilómetros hacia su propia meta', (
      tester,
    ) async {
      await pumpSheet(
        tester,
        const TrackingExercise(
          selectedType: ExerciseType.running,
          timeElapsed: Duration(minutes: 10),
          distance: 1500,
        ),
      );

      expect(find.text('Meta: 3 km'), findsOneWidget);
      expect(find.text('1.50 km · 50%'), findsOneWidget);
    });

    testWidgets('ciclismo usa la meta de ciclismo, no la de running', (
      tester,
    ) async {
      await pumpSheet(
        tester,
        const TrackingExercise(
          selectedType: ExerciseType.cycling,
          timeElapsed: Duration(minutes: 10),
          distance: 3500,
        ),
      );

      expect(find.text('Meta: 7 km'), findsOneWidget);
      expect(find.text('3.50 km · 50%'), findsOneWidget);
    });

    testWidgets('al alcanzar la meta lo celebra y la barra no pasa de 100 %', (
      tester,
    ) async {
      await pumpSheet(
        tester,
        const TrackingExercise(
          selectedType: ExerciseType.walk,
          timeElapsed: Duration(minutes: 40),
          steps: 5000,
        ),
      );

      expect(find.text('¡Meta alcanzada! 4000 pasos'), findsOneWidget);
      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.value, 1.0);
    });
  });

  // ───────────────────────── Progreso (registros) ─────────────────────────

  group('Progreso', () {
    Running run() => Running(
      activityID: 'a',
      userUUID: 'user',
      duration: const Duration(minutes: 25),
      caloriesBurned: 155,
      registeredAt: DateTime(2026, 10, 26, 10, 53),
      distance: 3400,
      avgPace: 7.5,
      elevationGain: 45,
      avgCadence: 160,
      speed: 4.2,
      avgSpeed: 3,
    );

    Future<void> pumpView(WidgetTester tester, {ExerciseGoals? goals}) async {
      final goalsBloc = goalsBlocWith(goals)
        ..add(const LoadExerciseGoalsEvent());
      addTearDown(goalsBloc.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: MultiBlocProvider(
            providers: [
              BlocProvider<ExerciseGoalsBloc>.value(value: goalsBloc),
              BlocProvider(
                create: (_) =>
                    ExerciseGetAllBLoc(allExerciseUseCase: _All([run()])),
              ),
              BlocProvider(
                create: (_) => ExerciseGetSamplesBLoc(
                  getRecentSamplesUseCase: _NoSamples(),
                ),
              ),
            ],
            child: AerobicRecordsView<Running>(
              categoryID: ExerciseCategoryIds.running,
              title: 'Running',
              averageSpeedOf: (running) => running.avgSpeed,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('sin meta propia invita a establecerla y usa la predeterminada', (
      tester,
    ) async {
      await pumpView(tester);

      expect(find.text('¡Ponte una meta de running!'), findsOneWidget);
      expect(find.textContaining('Mientras tanto usamos 3 km.'), findsOneWidget);
      expect(find.text('Establecer mi meta'), findsOneWidget);
      // El anillo y el resumen usan 3 km (antes, fijo en 10).
      expect(find.textContaining('/ 3'), findsOneWidget);
      expect(find.text('Meta'), findsOneWidget);
      expect(find.text('3 km'), findsOneWidget);
    });

    testWidgets('con meta propia no insiste y muestra su meta', (tester) async {
      await pumpView(
        tester,
        goals: ExerciseGoals.defaults().withTarget(
          ExerciseCategoryIds.running,
          5.5,
        ),
      );

      expect(find.text('¡Ponte una meta de running!'), findsNothing);
      expect(find.text('Establecer mi meta'), findsNothing);
      expect(find.textContaining('/ 5.5'), findsOneWidget);
      expect(find.text('5.5 km'), findsOneWidget);
    });

    testWidgets('una meta de otro ejercicio no cuenta como meta de running', (
      tester,
    ) async {
      await pumpView(
        tester,
        goals: ExerciseGoals.defaults().withTarget(
          ExerciseCategoryIds.cycling,
          20,
        ),
      );

      expect(find.text('¡Ponte una meta de running!'), findsOneWidget);
      expect(find.textContaining('/ 3'), findsOneWidget);
    });
  });

  group('Textos de las metas', () {
    test('formatea cantidades sin ceros sobrantes', () {
      expect(formatGoalAmount(4000), '4000');
      expect(formatGoalAmount(3), '3');
      expect(formatGoalAmount(2.5), '2.5');
      expect(formatGoalAmount(2.25), '2.25');
    });

    test('meta con unidad y nombre del ejercicio', () {
      expect(formatGoalTarget(ExerciseCategoryIds.walk, 4000), '4000 pasos');
      expect(formatGoalTarget(ExerciseCategoryIds.running, 3), '3 km');
      expect(goalTitle(ExerciseCategoryIds.cycling), 'Meta de ciclismo');
    });

    test('cada tipo de ejercicio de la sesión mapea a su categoría', () {
      expect(ExerciseType.walk.categoryID, ExerciseCategoryIds.walk);
      expect(ExerciseType.running.categoryID, ExerciseCategoryIds.running);
      expect(ExerciseType.cycling.categoryID, ExerciseCategoryIds.cycling);
    });
  });
}

// ───────────────────────── Dobles de prueba ─────────────────────────

class _FakeUseCase implements IExerciseTrackUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePermissions implements IExercisePermissionService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Bloc que deja emitir estados a mano (emit es protegido).
class _TestTrackingBloc extends ExerciseTrackingBloc {
  _TestTrackingBloc()
    : super(
        usecases: {for (final t in ExerciseType.values) t: _FakeUseCase()},
        permissionService: _FakePermissions(),
      );

  void push(ExerciseTrackingState state) => emit(state);
}

class _All implements IGetAllExerciseUseCase {
  _All(this.data);
  final List<IPhysicalActivity> data;

  @override
  Future<List<IPhysicalActivity>?> execute() async => data;
}

class _NoSamples implements IGetSamplesUseCase {
  @override
  Future<List<IActivitySample>?> execute(String activityID) async => const [];
}
