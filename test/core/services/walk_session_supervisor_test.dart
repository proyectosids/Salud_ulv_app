import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/walk_session.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/services/error_handlers.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/walk_session_supervisor.dart';

// UC-202 · la supervisión aplica las reglas sobre un motor falso, con reloj
// controlado por la prueba (sin temporizadores reales).

class _FakeEngine implements IWalkSessionEngine {
  bool running = false;
  bool startsSession = true;
  int stepCount = 0;
  double meters = 0;
  int nativeSteps = 0;
  Object? saveError;
  Duration elapsedTime = Duration.zero;
  final calls = <String>[];

  int count(String call) => calls.where((entry) => entry == call).length;

  @override
  Stream<Duration>? get elapsedStream => null;
  @override
  double? get distance => meters;
  @override
  Duration? get elapsed => elapsedTime;
  @override
  double? get caloriesBurned => 0;
  @override
  int? get steps => stepCount;
  @override
  Coordinates? get startLocation => null;
  @override
  Coordinates? get currentLocation => null;
  @override
  bool get isRunning => running;
  @override
  int get platformLiveSteps => nativeSteps;

  @override
  Future<void> start() async {
    calls.add('start');
    running = startsSession;
  }

  @override
  void pause() => calls.add('pause');

  @override
  void resume() => calls.add('resume');

  @override
  Future<void> save() async {
    calls.add('save');
    final error = saveError;
    if (error != null) {
      if (error is ExerciseValidationException) running = false;
      throw error;
    }
    running = false;
  }

  @override
  Future<void> discard() async {
    calls.add('discard');
    running = false;
  }

  @override
  Future<void> stopAndSave() async {
    calls.add('stopAndSave');
    running = false;
  }

  @override
  void reset() => calls.add('reset');
}

void main() {
  late _FakeEngine engine;
  late DateTime now;
  late WalkSessionSupervisor supervisor;
  late List<WalkSessionEvent> events;

  Future<void> start() async {
    await supervisor.start();
    supervisor.events.listen(events.add);
  }

  /// Avanza el reloj [total] en pasos de [step], llamando a tick en cada uno.
  Future<void> run(
    Duration total, {
    Duration step = const Duration(seconds: 10),
    void Function()? eachStep,
  }) async {
    for (var elapsed = Duration.zero; elapsed < total; elapsed += step) {
      now = now.add(step);
      eachStep?.call();
      await supervisor.tick();
    }
    await pumpEventQueue();
  }

  setUp(() {
    engine = _FakeEngine();
    now = DateTime(2026, 5, 10, 9, 0);
    events = [];
    supervisor = WalkSessionSupervisor(
      engine: engine,
      clock: () => now,
      autoTick: false,
    );
  });

  tearDown(() => supervisor.dispose());

  group('pausa por inactividad', () {
    test('mientras haya pasos nunca se pausa', () async {
      await start();
      await run(
        const Duration(minutes: 20),
        eachStep: () => engine.stepCount++,
      );
      expect(engine.count('pause'), 0);
      expect(supervisor.pauseReason, WalkPauseReason.none);
      expect(events, isEmpty);
    });

    test('a los 5 min sin movimiento pausa el motor y avisa', () async {
      await start();
      await run(const Duration(minutes: 4, seconds: 50));
      expect(engine.count('pause'), 0);

      await run(const Duration(seconds: 20));
      expect(engine.count('pause'), 1);
      expect(supervisor.pauseReason, WalkPauseReason.inactivity);
      expect(events, [isA<WalkAutoPaused>()]);
    });

    test('un paso a mitad de camino reinicia los 5 minutos', () async {
      await start();
      await run(const Duration(minutes: 4));
      engine.stepCount++;
      await run(const Duration(minutes: 4));
      expect(engine.count('pause'), 0);

      await run(const Duration(minutes: 2));
      expect(engine.count('pause'), 1);
    });

    test(
      'el GPS acumulando distancia también cuenta como movimiento',
      () async {
        await start();
        await run(
          const Duration(minutes: 12),
          eachStep: () => engine.meters += 2,
        );
        expect(engine.count('pause'), 0);
      },
    );
  });

  group('reanudación automática', () {
    Future<void> pauseByInactivity() async {
      await start();
      await run(const Duration(minutes: 6));
      expect(supervisor.pauseReason, WalkPauseReason.inactivity);
      events.clear();
    }

    test('una ráfaga de pasos reanuda y avisa', () async {
      await pauseByInactivity();
      engine.nativeSteps = 100; // el podómetro ya traía pasos acumulados
      await run(const Duration(seconds: 1), step: const Duration(seconds: 1));

      await run(
        const Duration(seconds: 12),
        step: const Duration(seconds: 1),
        eachStep: () => engine.nativeSteps++,
      );

      expect(engine.count('resume'), 1);
      expect(supervisor.pauseReason, WalkPauseReason.none);
      expect(events, [isA<WalkAutoResumed>()]);
    });

    test('pasos aislados no reanudan', () async {
      await pauseByInactivity();
      await run(
        const Duration(minutes: 10),
        step: const Duration(seconds: 30),
        eachStep: () => engine.nativeSteps += 2,
      );
      expect(engine.count('resume'), 0);
    });

    test('tras reanudar, los 5 minutos se cuentan desde cero', () async {
      await pauseByInactivity();
      await run(
        const Duration(seconds: 12),
        step: const Duration(seconds: 1),
        eachStep: () => engine.nativeSteps++,
      );
      expect(engine.count('resume'), 1);

      await run(const Duration(minutes: 4));
      expect(engine.count('pause'), 1, reason: 'aún no vuelve a pausarse');

      await run(const Duration(minutes: 2));
      expect(engine.count('pause'), 2);
    });
  });

  group('detención por inactividad', () {
    test('a los 30 min sin movimiento guarda y avisa', () async {
      await start();
      engine.elapsedTime = const Duration(minutes: 20);
      engine.meters = 1800;

      await run(const Duration(minutes: 31));

      expect(engine.count('save'), 1);
      expect(supervisor.isActive, isFalse);
      final stopped = events.whereType<WalkAutoStopped>().single;
      expect(stopped.reason, WalkStopReason.inactivity);
      expect(stopped.saved, isTrue);
      expect(stopped.distanceMeters, 1800);
      expect(stopped.elapsed, const Duration(minutes: 20));
    });

    test('si es demasiado corta se descarta y se avisa por qué', () async {
      await start();
      engine.saveError = const ExerciseValidationException('muy corta');

      await run(const Duration(minutes: 31));

      final stopped = events.whereType<WalkAutoStopped>().single;
      expect(stopped.saved, isFalse);
      expect(stopped.message, 'muy corta');
      expect(supervisor.isActive, isFalse);
      expect(engine.count('stopAndSave'), 0, reason: 'el motor ya descartó');
    });

    test('si guardar falla, libera los sensores', () async {
      await start();
      engine.saveError = StateError('base de datos bloqueada');

      await run(const Duration(minutes: 31));

      expect(engine.count('stopAndSave'), 1);
      final stopped = events.whereType<WalkAutoStopped>().single;
      expect(stopped.saved, isFalse);
      expect(stopped.message, 'No se pudo guardar la actividad');
      expect(supervisor.isActive, isFalse);
    });

    test('tras detenerse ya no vigila ni vuelve a avisar', () async {
      await start();
      await run(const Duration(minutes: 31));
      final before = events.length;

      await run(const Duration(hours: 2), step: const Duration(minutes: 1));

      expect(events, hasLength(before));
      expect(engine.count('save'), 1);
    });
  });

  group('cambio de día', () {
    test('a las 00:00 guarda la actividad y avisa', () async {
      now = DateTime(2026, 5, 10, 23, 50);
      await start();

      await run(
        const Duration(minutes: 9, seconds: 50),
        eachStep: () => engine.stepCount++, // sigue caminando
      );
      expect(engine.count('save'), 0, reason: 'todavía es el mismo día');

      await run(
        const Duration(seconds: 30),
        eachStep: () => engine.stepCount++,
      );
      expect(engine.count('save'), 1);
      expect(
        events.whereType<WalkAutoStopped>().single.reason,
        WalkStopReason.midnight,
      );
    });

    test('también cierra una pausa del usuario', () async {
      now = DateTime(2026, 5, 10, 23, 30);
      await start();
      supervisor.pauseByUser();

      await run(const Duration(hours: 1), step: const Duration(minutes: 1));

      expect(engine.count('save'), 1);
      expect(
        events.whereType<WalkAutoStopped>().single.reason,
        WalkStopReason.midnight,
      );
    });
  });

  group('pausa del usuario', () {
    test('es firme: ni se reanuda ni se detiene por inactividad', () async {
      await start();
      supervisor.pauseByUser();

      await run(
        const Duration(hours: 3),
        step: const Duration(seconds: 30),
        eachStep: () => engine.nativeSteps += 5, // camina mucho
      );

      expect(engine.count('resume'), 0);
      expect(engine.count('save'), 0);
      expect(supervisor.pauseReason, WalkPauseReason.user);
      expect(events, isEmpty);
    });

    test('reanudar reinicia la cuenta de inactividad', () async {
      await start();
      supervisor.pauseByUser();
      await run(const Duration(minutes: 30), step: const Duration(minutes: 1));

      supervisor.resumeByUser();
      expect(engine.count('resume'), 1);
      expect(supervisor.pauseReason, WalkPauseReason.none);

      await run(const Duration(minutes: 4));
      expect(engine.count('pause'), 1, reason: 'solo la pausa del usuario');
    });

    test(
      'pausar estando en pausa por inactividad no pausa dos veces',
      () async {
        await start();
        await run(const Duration(minutes: 6));
        expect(engine.count('pause'), 1);

        supervisor.pauseByUser();
        expect(engine.count('pause'), 1);
        expect(supervisor.pauseReason, WalkPauseReason.user);

        supervisor.resumeByUser();
        expect(engine.count('resume'), 1);
      },
    );

    test('reanudar sin estar en pausa no hace nada', () async {
      await start();
      supervisor.resumeByUser();
      expect(engine.count('resume'), 0);
    });
  });

  group('inicio y cierre', () {
    test('sin sesión de usuario el motor no arranca y no se vigila', () async {
      engine.startsSession = false;
      await start();
      expect(supervisor.isActive, isFalse);
      await run(const Duration(minutes: 40));
      expect(events, isEmpty);
    });

    test('iniciar dos veces no abre otra actividad', () async {
      await start();
      await supervisor.start();
      expect(engine.count('start'), 1);
    });

    test('guardar por la persona termina la vigilancia', () async {
      await start();
      await supervisor.save();
      expect(engine.count('save'), 1);
      expect(supervisor.isActive, isFalse);
    });

    test('si guardar lanza (muy corta) la sesión termina igual', () async {
      await start();
      engine.saveError = const ExerciseValidationException('muy corta');
      await expectLater(
        supervisor.save(),
        throwsA(isA<ExerciseValidationException>()),
      );
      expect(supervisor.isActive, isFalse);
    });

    test('descartar termina la vigilancia', () async {
      await start();
      await supervisor.discard();
      expect(engine.count('discard'), 1);
      expect(supervisor.isActive, isFalse);
    });
  });

  group('inicio automático (Fase 2)', () {
    test('start(automatic: true) avisa que la actividad empezó sola', () async {
      final started = <WalkSessionEvent>[];
      supervisor.events.listen(started.add);

      await supervisor.start(automatic: true);
      await pumpEventQueue();

      expect(started, [isA<WalkAutoStarted>()]);
      expect(supervisor.isActive, isTrue);
    });

    test('un inicio normal no avisa nada', () async {
      final started = <WalkSessionEvent>[];
      supervisor.events.listen(started.add);

      await supervisor.start();
      await pumpEventQueue();

      expect(started, isEmpty);
    });

    test(
      'si el motor no arranca (sin usuario) no hay aviso ni sesión',
      () async {
        engine.startsSession = false;
        final started = <WalkSessionEvent>[];
        supervisor.events.listen(started.add);

        await supervisor.start(automatic: true);
        await pumpEventQueue();

        expect(started, isEmpty);
        expect(supervisor.isActive, isFalse);
      },
    );

    test('con una sesión ya abierta no la inicia ni avisa otra vez', () async {
      await supervisor.start();
      final started = <WalkSessionEvent>[];
      supervisor.events.listen(started.add);

      await supervisor.start(automatic: true);
      await pumpEventQueue();

      expect(started, isEmpty);
      expect(engine.count('start'), 1);
    });

    test(
      'una actividad iniciada sola se vigila igual que una manual',
      () async {
        await supervisor.start(automatic: true);
        supervisor.events.listen(events.add);

        now = now.add(const Duration(minutes: 5));
        await supervisor.tick();

        expect(events, [isA<WalkAutoPaused>()]);
      },
    );
  });
}
