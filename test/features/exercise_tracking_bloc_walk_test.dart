import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/walk_session.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/services/exercise_activity_gate.dart';

// UC-202 · el bloc retoma una caminata que sigue en el servicio y refleja las
// pausas / reanudaciones / detenciones automáticas.
//
// Solo se ejercitan los caminos con un rastreador "alojado en el servicio": son
// los que no tocan el plugin del servicio en segundo plano (que no existe en
// una prueba de unidad).

class _HostedWalkTracker
    implements
        IExerciseTrackUseCase,
        IStepTrackable,
        ILocationTrackable,
        IAutoSessionTrackable,
        IBackgroundHostedTracker {
  WalkSessionSnapshot? snapshot;
  WalkPauseReason reason = WalkPauseReason.none;
  Duration elapsedValue = Duration.zero;
  int? stepsValue;

  final events = StreamController<WalkSessionEvent>.broadcast();
  final ticks = StreamController<Duration>.broadcast();

  @override
  Future<WalkSessionSnapshot?> restore() async => snapshot;

  @override
  bool get isSessionActive => snapshot?.isActive ?? false;

  @override
  Stream<WalkSessionEvent> get sessionEvents => events.stream;
  @override
  WalkPauseReason get pauseReason => reason;

  @override
  Stream<Duration>? get elapsedStream => ticks.stream;
  @override
  Duration? get elapsed => elapsedValue;
  @override
  double? get distance => 250;
  @override
  double? get caloriesBurned => 12;
  @override
  int? get steps => stepsValue;
  @override
  Coordinates? get startLocation => null;
  @override
  Coordinates? get currentLocation => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Caminata que vive dentro de la app (iOS): no es un rastreador alojado en el
/// servicio, pero sí avisa de sus cambios y dice si hay una sesión en curso.
class _LocalWalkTracker
    implements
        IExerciseTrackUseCase,
        IStepTrackable,
        ILocationTrackable,
        IAutoSessionTrackable {
  bool active = false;
  WalkPauseReason reason = WalkPauseReason.none;
  Duration elapsedValue = Duration.zero;

  final events = StreamController<WalkSessionEvent>.broadcast();
  final ticks = StreamController<Duration>.broadcast();

  @override
  bool get isSessionActive => active;
  @override
  Stream<WalkSessionEvent> get sessionEvents => events.stream;
  @override
  WalkPauseReason get pauseReason => reason;

  @override
  Stream<Duration>? get elapsedStream => ticks.stream;
  @override
  Duration? get elapsed => elapsedValue;
  @override
  double? get distance => 90;
  @override
  double? get caloriesBurned => 4;
  @override
  int? get steps => 120;
  @override
  Coordinates? get startLocation => null;
  @override
  Coordinates? get currentLocation => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _OtherTracker implements IExerciseTrackUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _GrantedPermissions implements IExercisePermissionService {
  @override
  Future<ExercisePermissionResult> check() async =>
      const ExercisePermissionResult.granted();
  @override
  Future<ExercisePermissionResult> requestWhenNeeded() async =>
      const ExercisePermissionResult.granted();
  @override
  Future<bool> openSettingsFor(ExercisePermissionIssue issue) async => true;
}

void main() {
  late _HostedWalkTracker walk;
  late ExerciseTrackingBloc bloc;
  late List<ExerciseTrackingState> states;

  const route = [
    Coordinates(latitude: 25.67, longitude: -100.31),
    Coordinates(latitude: 25.68, longitude: -100.32),
  ];

  setUp(() {
    walk = _HostedWalkTracker()..stepsValue = 320;
    bloc = ExerciseTrackingBloc(
      permissionService: _GrantedPermissions(),
      usecases: {
        ExerciseType.walk: walk,
        ExerciseType.running: _OtherTracker(),
        ExerciseType.cycling: _OtherTracker(),
      },
    );
    states = [];
    bloc.stream.listen(states.add);
  });

  tearDown(() async {
    await bloc.close();
    await walk.events.close();
    await walk.ticks.close();
  });

  /// Retoma una caminata en marcha, como al reabrir la app.
  Future<void> resumeTracking() async {
    walk.snapshot = const WalkSessionSnapshot(
      phase: WalkSessionPhase.tracking,
      elapsed: Duration(minutes: 3),
      route: route,
    );
    bloc.add(SyncExerciseEvent());
    await pumpEventQueue();
    states.clear();
  }

  group('retomar al abrir la app', () {
    test('sin actividad en el servicio no cambia nada', () async {
      bloc.add(SyncExerciseEvent());
      await pumpEventQueue();

      expect(states, isEmpty);
      expect(bloc.state, isA<ExerciseInitial>());
    });

    test('una caminata en marcha vuelve a mostrarse con su ruta', () async {
      walk.elapsedValue = const Duration(minutes: 3);
      walk.snapshot = const WalkSessionSnapshot(
        phase: WalkSessionPhase.tracking,
        elapsed: Duration(minutes: 3),
        route: route,
      );

      bloc.add(SyncExerciseEvent());
      await pumpEventQueue();

      final state = states.single as TrackingExercise;
      expect(state.selectedType, ExerciseType.walk);
      expect(state.timeElapsed, const Duration(minutes: 3));
      expect(state.steps, 320);
      expect(state.restoredRoute, hasLength(2));
    });

    test('una pausa por inactividad se retoma como pausa automática', () async {
      walk.reason = WalkPauseReason.inactivity;
      walk.snapshot = const WalkSessionSnapshot(
        phase: WalkSessionPhase.paused,
        pauseReason: WalkPauseReason.inactivity,
        elapsed: Duration(minutes: 9),
      );

      bloc.add(SyncExerciseEvent());
      await pumpEventQueue();

      final state = states.single as ExercisePaused;
      expect(state.pausedForInactivity, isTrue);
    });

    test('la pausa de la persona no se marca como automática', () async {
      walk.reason = WalkPauseReason.user;
      walk.snapshot = const WalkSessionSnapshot(
        phase: WalkSessionPhase.paused,
        pauseReason: WalkPauseReason.user,
      );

      bloc.add(SyncExerciseEvent());
      await pumpEventQueue();

      expect((states.single as ExercisePaused).pausedForInactivity, isFalse);
    });

    test(
      'después de retomar, el cronómetro sigue actualizando la pantalla',
      () async {
        await resumeTracking();

        walk.ticks.add(const Duration(minutes: 3, seconds: 1));
        await pumpEventQueue();

        final state = states.single as TrackingExercise;
        expect(state.timeElapsed, const Duration(minutes: 3, seconds: 1));
        expect(
          state.restoredRoute,
          hasLength(2),
          reason: 'la ruta se conserva',
        );
      },
    );
  });

  group('cambios automáticos', () {
    test('la pausa por inactividad se refleja como pausa automática', () async {
      await resumeTracking();

      walk.reason = WalkPauseReason.inactivity;
      walk.events.add(const WalkAutoPaused());
      await pumpEventQueue();

      final state = states.single as ExercisePaused;
      expect(state.pausedForInactivity, isTrue);
    });

    test(
      'al reanudarse sola vuelve a "en marcha" sin duplicar el cronómetro',
      () async {
        await resumeTracking();
        walk.reason = WalkPauseReason.inactivity;
        walk.events.add(const WalkAutoPaused());
        await pumpEventQueue();
        states.clear();

        walk.reason = WalkPauseReason.none;
        walk.events.add(const WalkAutoResumed());
        await pumpEventQueue();
        expect(states.single, isA<TrackingExercise>());
        states.clear();

        // Un solo segundo del servicio = una sola actualización en pantalla.
        walk.ticks.add(const Duration(minutes: 4));
        await pumpEventQueue();
        expect(states, hasLength(1));
      },
    );

    test('detenida y guardada: avisa y vuelve al inicio', () async {
      await resumeTracking();

      walk.events.add(
        const WalkAutoStopped(
          reason: WalkStopReason.inactivity,
          saved: true,
          distanceMeters: 2300,
          elapsed: Duration(minutes: 31),
        ),
      );
      await pumpEventQueue();

      final stopped = states.first as ExerciseAutoStopped;
      expect(stopped.saved, isTrue);
      expect(stopped.message, contains('Caminata guardada'));
      expect(stopped.message, contains('falta de movimiento'));
      expect(states.last, isA<ExerciseInitial>());
    });

    test('detenida sin guardar explica el motivo', () async {
      await resumeTracking();

      walk.events.add(
        const WalkAutoStopped(
          reason: WalkStopReason.midnight,
          saved: false,
          message: 'Actividad muy corta',
        ),
      );
      await pumpEventQueue();

      final stopped = states.first as ExerciseAutoStopped;
      expect(stopped.saved, isFalse);
      expect(stopped.message, contains('descartada'));
      expect(stopped.message, contains('Actividad muy corta'));
    });

    test('los avisos sin actividad en pantalla se ignoran', () async {
      walk.events.add(const WalkAutoPaused());
      await pumpEventQueue();

      expect(states, isEmpty);
    });

    test('tras detenerse sola ya no conserva la ruta anterior', () async {
      await resumeTracking();
      walk.events.add(
        const WalkAutoStopped(reason: WalkStopReason.inactivity, saved: true),
      );
      await pumpEventQueue();
      states.clear();

      // Una actividad nueva retomada después no hereda la ruta vieja.
      walk.snapshot = const WalkSessionSnapshot(
        phase: WalkSessionPhase.tracking,
      );
      bloc.add(SyncExerciseEvent());
      await pumpEventQueue();

      expect((states.single as TrackingExercise).restoredRoute, isNull);
    });
  });

  // ── Fase 2: modo automático ─────────────────────────────────────────────

  group('modo automático', () {
    test('una caminata iniciada sola se muestra en pantalla', () async {
      walk.elapsedValue = const Duration(seconds: 2);

      walk.events.add(const WalkAutoStarted());
      await pumpEventQueue();

      final state = states.single as TrackingExercise;
      expect(state.selectedType, ExerciseType.walk);
      expect(state.restoredRoute, isNull);
    });

    test(
      'aunque la pantalla estuviera en otro ejercicio, pasa a Caminata',
      () async {
        bloc.add(SelectExerciseTypeEvent(ExerciseType.cycling));
        await pumpEventQueue();
        states.clear();

        walk.events.add(const WalkAutoStarted());
        await pumpEventQueue();

        expect(
          (states.single as TrackingExercise).selectedType,
          ExerciseType.walk,
        );
        expect(bloc.selectedType, ExerciseType.walk);
      },
    );

    test('si ya hay una actividad en pantalla, el aviso se ignora', () async {
      await resumeTracking();

      walk.events.add(const WalkAutoStarted());
      await pumpEventQueue();

      expect(states, isEmpty);
    });

    test(
      'después de iniciarse sola, el cronómetro actualiza la pantalla',
      () async {
        walk.events.add(const WalkAutoStarted());
        await pumpEventQueue();
        states.clear();

        walk.ticks.add(const Duration(seconds: 5));
        await pumpEventQueue();

        expect(
          (states.single as TrackingExercise).timeElapsed,
          const Duration(seconds: 5),
        );
      },
    );

    test(
      'al detenerse sola vuelve al inicio y se puede iniciar otra',
      () async {
        walk.events.add(const WalkAutoStarted());
        await pumpEventQueue();
        walk.events.add(
          const WalkAutoStopped(reason: WalkStopReason.inactivity, saved: true),
        );
        await pumpEventQueue();
        expect(bloc.state, isA<ExerciseInitial>());
        states.clear();

        walk.events.add(const WalkAutoStarted());
        await pumpEventQueue();

        expect(states.single, isA<TrackingExercise>());
      },
    );
  });

  group('modo automático · caminata local (iOS)', () {
    late _LocalWalkTracker local;
    late ExerciseTrackingBloc localBloc;
    late List<ExerciseTrackingState> localStates;

    setUp(() {
      local = _LocalWalkTracker();
      localBloc = ExerciseTrackingBloc(
        permissionService: _GrantedPermissions(),
        usecases: {
          ExerciseType.walk: local,
          ExerciseType.running: _OtherTracker(),
          ExerciseType.cycling: _OtherTracker(),
        },
      );
      localStates = [];
      localBloc.stream.listen(localStates.add);
    });

    tearDown(() async {
      await localBloc.close();
      await local.events.close();
      await local.ticks.close();
    });

    test(
      'una caminata iniciada sola antes de crear el bloc se retoma',
      () async {
        local.active = true;
        local.elapsedValue = const Duration(minutes: 2);

        localBloc.add(SyncExerciseEvent());
        await pumpEventQueue();

        final state = localStates.single as TrackingExercise;
        expect(state.timeElapsed, const Duration(minutes: 2));
        expect(state.steps, 120);
      },
    );

    test(
      'si estaba en pausa por inactividad, se retoma como pausa automática',
      () async {
        local.active = true;
        local.reason = WalkPauseReason.inactivity;

        localBloc.add(SyncExerciseEvent());
        await pumpEventQueue();

        expect(
          (localStates.single as ExercisePaused).pausedForInactivity,
          isTrue,
        );
      },
    );

    test('sin sesión en curso no cambia nada', () async {
      localBloc.add(SyncExerciseEvent());
      await pumpEventQueue();

      expect(localStates, isEmpty);
    });

    test('un aviso de inicio automático la muestra en pantalla', () async {
      local.events.add(const WalkAutoStarted());
      await pumpEventQueue();

      expect(localStates.single, isA<TrackingExercise>());
    });
  });

  group('compuerta de actividad', () {
    test(
      'marca ocupado con una actividad en pantalla y libre al terminar',
      () async {
        final gate = ExerciseActivityGate();
        final gatedBloc = ExerciseTrackingBloc(
          permissionService: _GrantedPermissions(),
          activityGate: gate,
          usecases: {
            ExerciseType.walk: walk,
            ExerciseType.running: _OtherTracker(),
            ExerciseType.cycling: _OtherTracker(),
          },
        );
        addTearDown(gatedBloc.close);
        expect(gate.isBusy, isFalse);

        walk.events.add(const WalkAutoStarted());
        await pumpEventQueue();
        expect(gate.isBusy, isTrue);

        walk.events.add(
          const WalkAutoStopped(reason: WalkStopReason.inactivity, saved: true),
        );
        await pumpEventQueue();
        expect(gate.isBusy, isFalse);
      },
    );
  });
}
