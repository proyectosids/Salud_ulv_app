import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/data/DTOs/walk_dto.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/excercise_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_preferences_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/auto_recording_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_today_walk_totals.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/walk_recording_mode_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/today_walk_totals_bloc/today_walk_totals_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/today_walk_totals_bloc/today_walk_totals_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_event.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/auto_walk_today_card.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/exercise_list_widgets.dart';

// UC-202 · Fase 2: etiqueta Automática / Manual de las caminatas y progreso de
// hoy en el Home.

Walk _walk({
  bool automatic = false,
  DateTime? at,
  int steps = 1000,
  double meters = 800,
}) => Walk(
  activityID: 'a',
  userUUID: 'u',
  category: 1,
  duration: const Duration(minutes: 10),
  caloriesBurned: 50,
  registeredAt: at ?? DateTime.now(),
  distance: meters,
  avgPace: 0,
  elevationGain: 0,
  avgCadence: 0,
  steps: steps,
  avgSteps: 0,
  isAutomatic: automatic,
);

ThemeData _theme() => ThemeData(
  extensions: const [
    AppColors.light,
    AppSpacing.standard,
    AppFonts.standard,
    AppIconSizes.standard,
    AppShadows.standard,
  ],
);

class _Repo implements IExerciseLocalRepo {
  _Repo(this.items);
  final List<IPhysicalActivity> items;

  @override
  Future<List<IPhysicalActivity>?> getAll(String userUUID) async => items;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Session implements ICurrentUserSession {
  _Session(this.uuid);
  final String? uuid;

  @override
  Future<String?> getCurrentUserUUID() async => uuid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('etiqueta en el historial', () {
    Future<void> pumpCard(WidgetTester tester, IAerobics activity) =>
        tester.pumpWidget(
          MaterialApp(
            theme: _theme(),
            home: Scaffold(body: ActivityCard(activity: activity)),
          ),
        );

    testWidgets('caminata automática', (tester) async {
      await pumpCard(tester, _walk(automatic: true));
      expect(find.text('Caminata · Automática'), findsOneWidget);
    });

    testWidgets('caminata manual', (tester) async {
      await pumpCard(tester, _walk());
      expect(find.text('Caminata · Manual'), findsOneWidget);
    });

    testWidgets('el resto de la tarjeta conserva su formato', (tester) async {
      await pumpCard(tester, _walk(steps: 1234, meters: 2500));
      expect(find.text('2.50 km'), findsOneWidget);
      expect(find.text('1234 pasos'), findsOneWidget);
    });
  });

  group('WalkDTO', () {
    test('lee el modo guardado', () {
      Map<String, dynamic> row(String? mode) => {
        'activityID': 'a',
        'userUUID': 'u',
        'categoryID': 1,
        'duration_ms': 1000,
        'registeredAt': DateTime(2026, 1, 1).toIso8601String(),
        'recordingMode': mode,
      };
      expect(WalkDTO.fromMap(row('automatic')).toDomain().isAutomatic, isTrue);
      expect(WalkDTO.fromMap(row('manual')).toDomain().isAutomatic, isFalse);
      expect(WalkDTO.fromMap(row(null)).toDomain().isAutomatic, isFalse);
    });

    test('se guarda en local pero no se envía a la API', () {
      final dto = WalkDTO.fromDomain(_walk(automatic: true));

      expect(dto.toMapFields()['recordingMode'], 'automatic');
      expect(dto.toMap().containsKey('recordingMode'), isFalse);
    });
  });

  group('totales de hoy', () {
    final now = DateTime(2026, 5, 10, 18);

    test('suma solo las caminatas de hoy, manuales y automáticas', () async {
      final useCase = GetTodayWalkTotalsUseCase(
        _Repo([
          _walk(at: DateTime(2026, 5, 10, 8), steps: 1000, meters: 800),
          _walk(
            at: DateTime(2026, 5, 10, 12),
            steps: 500,
            meters: 400,
            automatic: true,
          ),
          _walk(at: DateTime(2026, 5, 9, 23, 59), steps: 9999),
        ]),
        _Session('u'),
        clock: () => now,
      );

      final totals = await useCase.execute();

      expect(totals.walks, 2);
      expect(totals.steps, 1500);
      expect(totals.distanceMeters, 1200);
      expect(totals.calories, 100);
      expect(totals.duration, const Duration(minutes: 20));
    });

    test('sin sesión de usuario devuelve ceros', () async {
      final useCase = GetTodayWalkTotalsUseCase(
        _Repo([_walk()]),
        _Session(null),
      );

      expect((await useCase.execute()).walks, 0);
    });
  });

  group('progreso de hoy en el Home', () {
    testWidgets('muestra pasos, distancia, calorías y tiempo', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: TodayWalkProgress(
                saved: TodayWalkTotals(
                  steps: 3200,
                  distanceMeters: 2500,
                  calories: 120,
                  duration: Duration(minutes: 30),
                  walks: 2,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Hoy · registro automático'), findsOneWidget);
      expect(find.text('3200 pasos'), findsOneWidget);
      expect(find.text('2.50 km'), findsOneWidget);
      expect(find.text('120 kcal'), findsOneWidget);
      expect(find.text('30:00'), findsOneWidget);
    });

    testWidgets('suma la caminata en curso en vivo', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: TodayWalkProgress(
                saved: TodayWalkTotals(steps: 1000, walks: 1),
                live: TrackingExercise(
                  selectedType: ExerciseType.walk,
                  timeElapsed: Duration(minutes: 1),
                  steps: 250,
                  distance: 180,
                  caloriesBurned: 9,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Hoy · caminando'), findsOneWidget);
      expect(find.text('1250 pasos'), findsOneWidget);
      expect(find.text('0.18 km'), findsOneWidget);
    });
  });

  group('la tarjeta solo aparece con el modo automático', () {
    Future<void> pump(WidgetTester tester, WalkRecordingMode mode) async {
      final preferences = _Preferences()..mode = mode;
      final modeBloc = WalkRecordingModeBloc(
        useCase: WalkRecordingModeUseCase(
          preferences: preferences,
          permissions: _Permissions(),
          recorder: _Recorder(),
        ),
      )..add(LoadWalkRecordingModeEvent());
      final totals = TodayWalkTotalsBloc(
        useCase: GetTodayWalkTotalsUseCase(
          _Repo([_walk(steps: 700)]),
          _Session('u'),
        ),
      )..add(LoadTodayWalkTotalsEvent());
      final tracking = ExerciseTrackingBloc(
        permissionService: _Perms(),
        usecases: {for (final t in ExerciseType.values) t: _Tracker()},
      );
      addTearDown(modeBloc.close);
      addTearDown(totals.close);
      addTearDown(tracking.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: Scaffold(
            body: MultiBlocProvider(
              providers: [
                BlocProvider.value(value: modeBloc),
                BlocProvider.value(value: totals),
                BlocProvider<ExerciseTrackingBloc>.value(value: tracking),
              ],
              child: const SingleChildScrollView(child: AutoWalkTodayCard()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('automático: se muestra con lo de hoy', (tester) async {
      await pump(tester, WalkRecordingMode.automatic);

      expect(find.text('Hoy · registro automático'), findsOneWidget);
      expect(find.text('700 pasos'), findsOneWidget);
    });

    testWidgets('manual: no se muestra', (tester) async {
      await pump(tester, WalkRecordingMode.manual);

      expect(find.text('Hoy · registro automático'), findsNothing);
    });
  });
}

class _Preferences implements IExercisePreferencesRepo {
  WalkRecordingMode mode = WalkRecordingMode.manual;
  @override
  Future<WalkRecordingMode> loadWalkRecordingMode() async => mode;
  @override
  Future<void> saveWalkRecordingMode(WalkRecordingMode value) async =>
      mode = value;
}

class _Permissions implements IAutoRecordingPermissionService {
  @override
  Future<AutoRecordingPermissionResult> requestForAutomatic() async =>
      const AutoRecordingPermissionResult.granted();
  @override
  Future<bool> openSettingsFor(AutoRecordingPermissionResult r) async => true;
}

class _Recorder implements IAutoRecordable {
  @override
  bool get automaticRecordingEnabled => false;
  @override
  Future<bool> setAutomaticRecording(bool enabled) async => true;
}

class _Perms implements IExercisePermissionService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Tracker implements IExerciseTrackUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
