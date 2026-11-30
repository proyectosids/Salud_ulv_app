import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/recent_activities_section.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/progress_meter.dart';
import 'package:salud_ulv_app/src/features/services/local_notifications.dart';

import '../helpers/fake_exercise_goals.dart';

// Tarjetas de actividad reciente del Home.

class _RecentUseCase implements IGetRecentActivitiesUseCase {
  _RecentUseCase(this.data);

  final List<IPhysicalActivity> data;

  @override
  Future<List<IPhysicalActivity>> execute() async => data;
}

class _Perms implements IExercisePermissionService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Tracker implements IExerciseTrackUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _ride = Cycling(
  activityID: 'ride',
  userUUID: 'u',
  duration: const Duration(minutes: 23, seconds: 20),
  caloriesBurned: 65.3,
  registeredAt: DateTime(2026, 11, 26, 7, 15),
  distance: 3590,
  avgPace: 6.5,
  elevationGain: 10,
  avgCadence: 0,
  avgSpeed: 2.56,
);

final _walk = Walk(
  activityID: 'walk',
  userUUID: 'u',
  duration: const Duration(minutes: 18, seconds: 40),
  caloriesBurned: 92,
  registeredAt: DateTime(2026, 11, 25, 18, 40),
  distance: 1750,
  avgPace: 11,
  elevationGain: 4,
  avgCadence: 110,
  steps: 2283,
  avgSteps: 100,
);

Future<void> _pump(
  WidgetTester tester,
  List<IPhysicalActivity> data, {
  double width = 360,
  void Function(IAerobics)? onOpen,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 900);
  addTearDown(tester.view.reset);

  final recent = ExerciseGetRecentActivitiesBloc(
    recentActivitiesUseCase: _RecentUseCase(data),
  )..add(ExerciseGetRecentActivitiesEvent());
  final goals = goalsBlocWith();
  final tracking = ExerciseTrackingBloc(
    permissionService: _Perms(),
    usecases: {for (final t in ExerciseType.values) t: _Tracker()},
  );
  addTearDown(recent.close);
  addTearDown(goals.close);
  addTearDown(tracking.close);

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        extensions: const [
          AppColors.light,
          AppSpacing.standard,
          AppFonts.standard,
          AppIconSizes.standard,
          AppShadows.standard,
        ],
      ),
      home: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: recent),
          BlocProvider<ExerciseGoalsBloc>.value(value: goals),
          BlocProvider.value(value: tracking),
        ],
        child: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: RecentActivitiesSection(
              onOpenProgress: onOpen == null
                  ? null
                  : (_, activity) => onOpen(activity),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('una tarjeta Resumen por ejercicio, con fecha y datos', (
    tester,
  ) async {
    await _pump(tester, [_ride, _walk]);

    expect(find.text('Actividad reciente'), findsOneWidget);
    expect(find.text('Ciclismo'), findsOneWidget);
    expect(find.text('26 Noviembre 2026 · 7:15 AM'), findsOneWidget);
    expect(find.text('Has recorrido'), findsOneWidget);
    expect(find.text('3.59 km'), findsOneWidget);
    expect(find.text('Velocidad'), findsOneWidget);
    expect(find.text('9.2 km/h'), findsOneWidget);

    expect(find.text('Caminata'), findsOneWidget);
    expect(find.text('25 Noviembre 2026 · 6:40 PM'), findsOneWidget);
    expect(find.text('2283 pasos'), findsOneWidget);

    // Sin registros de running no hay tarjeta.
    expect(find.text('Running'), findsNothing);

    // Respeta el orden recibido (la más reciente arriba).
    expect(
      tester.getTopLeft(find.text('Ciclismo')).dy,
      lessThan(tester.getTopLeft(find.text('Caminata')).dy),
    );
  });

  testWidgets('el anillo es más pequeño y queda junto a los datos', (
    tester,
  ) async {
    await _pump(tester, [_walk]);

    final ring = find.byType(CircularProgressMeter);
    expect(tester.getSize(ring), const Size(110, 110));
    expect(
      tester.getTopLeft(find.text('Has completado')).dx,
      greaterThan(tester.getTopRight(ring).dx),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('en un teléfono estrecho no se desborda', (tester) async {
    await _pump(tester, [_ride, _walk], width: 300);

    expect(tester.takeException(), isNull);
  });

  testWidgets('al tocar una tarjeta avisa qué actividad abrir', (tester) async {
    final opened = <IAerobics>[];
    await _pump(tester, [_ride, _walk], onOpen: opened.add);

    await tester.tap(find.byKey(const ValueKey('recent-activity-3')));
    await tester.tap(find.text('2283 pasos'));

    expect(opened.map((a) => a.activityID), ['ride', 'walk']);
  });

  testWidgets('sin actividades muestra la invitación', (tester) async {
    await _pump(tester, const []);

    expect(
      find.text('Al parecer no hay actividades recientes'),
      findsOneWidget,
    );
    expect(find.text('Actividad reciente'), findsNothing);

    // El botón pide abrir la pestaña Actividades.
    addTearDown(() => openActivityRequest.value = false);
    await tester.tap(find.text('Comenzar actividad'));
    expect(openActivityRequest.value, isTrue);
  });
}
