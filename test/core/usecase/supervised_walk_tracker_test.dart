import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/walk_session.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/activity_event_notifier.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/walk_session_supervisor.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/auto_walk_controller.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/supervised_walk_tracker.dart';

import '../../helpers/fake_pedometer.dart';
import '../../helpers/fake_walk_engine.dart';

// UC-202 · la caminata supervisada se maneja como cualquier rastreador, pero
// se pausa/detiene sola y deja avisos del sistema.

class _RecordingNotifier implements IActivityEventNotifier {
  int prepared = 0;
  final shown = <WalkSessionEvent>[];
  Object? prepareError;
  Object? showError;

  @override
  Future<void> prepare() async {
    prepared++;
    final error = prepareError;
    if (error != null) throw error;
  }

  @override
  Future<void> show(WalkSessionEvent event) async {
    shown.add(event);
    final error = showError;
    if (error != null) throw error;
  }
}

void main() {
  late FakeWalkEngine engine;
  late DateTime now;
  late _RecordingNotifier notifier;
  late SupervisedWalkTracker tracker;

  Future<void> advance(Duration total) async {
    for (
      var elapsed = Duration.zero;
      elapsed < total;
      elapsed += const Duration(seconds: 10)
    ) {
      now = now.add(const Duration(seconds: 10));
      await tracker.supervisor.tick();
    }
    await pumpEventQueue();
  }

  setUp(() {
    engine = FakeWalkEngine();
    now = DateTime(2026, 5, 10, 9, 0);
    notifier = _RecordingNotifier();
    tracker = SupervisedWalkTracker(
      engine: engine,
      notifier: notifier,
      supervisor: WalkSessionSupervisor(
        engine: engine,
        clock: () => now,
        autoTick: false,
      ),
    );
  });

  tearDown(() => tracker.dispose());

  test('los datos los entrega el motor', () {
    engine
      ..meters = 1200
      ..stepCount = 1500
      ..elapsedTime = const Duration(minutes: 14)
      ..startPoint = const Coordinates(latitude: 1, longitude: 2)
      ..currentPoint = const Coordinates(latitude: 3, longitude: 4);

    expect(tracker.distance, 1200);
    expect(tracker.steps, 1500);
    expect(tracker.elapsed, const Duration(minutes: 14));
    expect(tracker.startLocation?.latitude, 1);
    expect(tracker.currentLocation?.longitude, 4);
    expect(tracker.caloriesBurned, 0);
  });

  group('iniciar', () {
    test('abre la sesión y prepara los avisos', () async {
      await tracker.start();
      await pumpEventQueue();

      expect(tracker.isActive, isTrue);
      expect(engine.count('start'), 1);
      expect(notifier.prepared, 1);
    });

    test('si los avisos fallan al prepararse, la actividad sigue', () async {
      notifier.prepareError = StateError('permiso denegado');

      await tracker.start();
      await pumpEventQueue();

      expect(tracker.isActive, isTrue);
    });
  });

  group('cambios automáticos', () {
    test('la pausa por inactividad deja un aviso del sistema', () async {
      await tracker.start();

      await advance(const Duration(minutes: 6));

      expect(notifier.shown, [isA<WalkAutoPaused>()]);
      expect(tracker.pauseReason, WalkPauseReason.inactivity);
      expect(engine.count('pause'), 1);
    });

    test('la detención sola avisa si se guardó', () async {
      await tracker.start();
      engine.meters = 800;

      await advance(const Duration(minutes: 31));

      final stopped = notifier.shown.whereType<WalkAutoStopped>().single;
      expect(stopped.saved, isTrue);
      expect(stopped.distanceMeters, 800);
      expect(tracker.isActive, isFalse);
    });

    test('un aviso que falla nunca afecta a la actividad', () async {
      notifier.showError = StateError('canal de notificaciones no disponible');
      await tracker.start();

      await advance(const Duration(minutes: 6));

      expect(tracker.isActive, isTrue);
      expect(tracker.pauseReason, WalkPauseReason.inactivity);
    });

    test('los avisos llegan también por sessionEvents', () async {
      await tracker.start();
      final events = <WalkSessionEvent>[];
      tracker.sessionEvents.listen(events.add);

      await advance(const Duration(minutes: 6));

      expect(events, [isA<WalkAutoPaused>()]);
    });
  });

  group('órdenes de la persona pasan por la supervisión', () {
    test('pausar es una pausa firme', () async {
      await tracker.start();

      tracker.pause();

      expect(tracker.pauseReason, WalkPauseReason.user);
      expect(engine.count('pause'), 1);
    });

    test('reanudar vuelve a marcha', () async {
      await tracker.start();
      tracker.pause();

      tracker.resume();

      expect(tracker.pauseReason, WalkPauseReason.none);
      expect(engine.count('resume'), 1);
    });

    test('guardar cierra la sesión', () async {
      await tracker.start();

      await tracker.save();

      expect(engine.count('save'), 1);
      expect(tracker.isActive, isFalse);
    });

    test('descartar cierra la sesión', () async {
      await tracker.start();

      await tracker.discard();

      expect(engine.count('discard'), 1);
      expect(tracker.isActive, isFalse);
    });
  });

  // ── Fase 2: modo automático ─────────────────────────────────────────────

  group('modo automático', () {
    late FakePedometer pedometer;
    late SupervisedWalkTracker autoTracker;
    var steps = 0;

    // Camina `seconds` segundos a 2 pasos/s con el reloj falso de la prueba.
    Future<void> walkFor(int seconds) async {
      for (var i = 0; i < seconds; i++) {
        now = now.add(const Duration(seconds: 1));
        steps += 2;
        pedometer.report(steps);
        await pumpEventQueue();
      }
    }

    setUp(() {
      pedometer = FakePedometer();
      steps = 0;
      late final SupervisedWalkTracker created;
      final controller = AutoWalkController(
        stepSource: pedometer.call,
        startSession: () => created.startAutomatically(),
        clock: () => now,
        retryAfterFailedStart: const Duration(milliseconds: 30),
      );
      created = autoTracker = SupervisedWalkTracker(
        engine: engine,
        notifier: notifier,
        autoRecording: controller,
        supervisor: WalkSessionSupervisor(
          engine: engine,
          clock: () => now,
          autoTick: false,
        ),
      );
    });

    tearDown(() => autoTracker.dispose());

    test('sin controlador no hay modo automático', () async {
      expect(tracker.automaticRecordingEnabled, isFalse);
      expect(await tracker.setAutomaticRecording(true), isFalse);
      expect(await tracker.setAutomaticRecording(false), isTrue);
    });

    test('activarlo empieza a escuchar el podómetro', () async {
      expect(await autoTracker.setAutomaticRecording(true), isTrue);

      expect(autoTracker.automaticRecordingEnabled, isTrue);
      expect(pedometer.active, 1);
    });

    test('activarlo prepara los avisos (en iOS pide el permiso)', () async {
      await autoTracker.setAutomaticRecording(true);
      await pumpEventQueue();

      expect(notifier.prepared, 1);
    });

    test('desactivarlo deja de escuchar', () async {
      await autoTracker.setAutomaticRecording(true);
      await autoTracker.setAutomaticRecording(false);
      await pumpEventQueue();

      expect(autoTracker.automaticRecordingEnabled, isFalse);
      expect(pedometer.active, 0);
    });

    test('al detectar una caminata la inicia sola y lo avisa', () async {
      final events = <WalkSessionEvent>[];
      autoTracker.sessionEvents.listen(events.add);
      await autoTracker.setAutomaticRecording(true);

      await walkFor(15);

      expect(autoTracker.isActive, isTrue);
      expect(engine.count('start'), 1);
      expect(events, [isA<WalkAutoStarted>()]);
      expect(notifier.shown, [isA<WalkAutoStarted>()]);
    });

    test('suelta el podómetro antes de que el motor abra el suyo', () async {
      final listenersAtStart = <int>[];
      engine.onStart = () => listenersAtStart.add(pedometer.active);
      await autoTracker.setAutomaticRecording(true);

      await walkFor(15);

      expect(listenersAtStart, [0]);
    });

    test('un inicio manual también suelta el podómetro antes', () async {
      final listenersAtStart = <int>[];
      engine.onStart = () => listenersAtStart.add(pedometer.active);
      await autoTracker.setAutomaticRecording(true);
      expect(pedometer.active, 1);

      await autoTracker.start();
      await pumpEventQueue();

      expect(listenersAtStart, [0]);
      expect(pedometer.maxActive, 1);
    });

    test(
      'si el inicio manual no abre sesión, el modo automático retoma',
      () async {
        engine.startsSession = false;
        await autoTracker.setAutomaticRecording(true);

        await autoTracker.start();
        await pumpEventQueue();

        expect(autoTracker.isActive, isFalse);
        expect(pedometer.active, 1);
      },
    );

    test('con una actividad en marcha no escucha el podómetro', () async {
      await autoTracker.setAutomaticRecording(true);
      await walkFor(15);
      await walkFor(60);

      expect(pedometer.listens, 1);
    });

    test('al guardar a mano espera una pausa antes de iniciar otra', () async {
      await autoTracker.setAutomaticRecording(true);
      await autoTracker.start();
      await autoTracker.save();
      await pumpEventQueue();
      expect(pedometer.active, 1, reason: 'vuelve a escuchar');

      // Sigue caminando: no se inicia otra actividad.
      engine.calls.clear();
      await walkFor(120);
      expect(engine.count('start'), 0);

      // Se queda quieta 5 min y vuelve a caminar.
      now = now.add(const Duration(minutes: 5));
      await walkFor(30);
      expect(engine.count('start'), 1);
    });

    test('al descartar a mano pasa lo mismo', () async {
      await autoTracker.setAutomaticRecording(true);
      await autoTracker.start();
      await autoTracker.discard();
      await pumpEventQueue();

      engine.calls.clear();
      await walkFor(120);
      expect(engine.count('start'), 0);
    });

    test(
      'guardar sin actividad no altera la espera del modo automático',
      () async {
        await autoTracker.setAutomaticRecording(true);
        await autoTracker.save(); // no había actividad
        await pumpEventQueue();

        // No se exige una pausa: la primera caminata se inicia normal.
        await walkFor(15);
        expect(engine.count('start'), 1);
      },
    );

    test('al detenerse sola por inactividad retoma de inmediato', () async {
      await autoTracker.setAutomaticRecording(true);
      await walkFor(15);
      expect(autoTracker.isActive, isTrue);

      for (var i = 0; i < 18; i++) {
        now = now.add(const Duration(minutes: 2));
        await autoTracker.supervisor.tick();
      }
      await pumpEventQueue();
      expect(autoTracker.isActive, isFalse);
      expect(pedometer.active, 1, reason: 'vuelve a escuchar');

      // La siguiente caminata abre una actividad nueva, sin esperar calma.
      engine.calls.clear();
      await walkFor(15);
      expect(engine.count('start'), 1);
    });

    test(
      'el aviso de inicio llega aunque falle el aviso del sistema',
      () async {
        notifier.showError = StateError('sin notificaciones');
        final events = <WalkSessionEvent>[];
        autoTracker.sessionEvents.listen(events.add);
        await autoTracker.setAutomaticRecording(true);

        await walkFor(15);

        expect(autoTracker.isActive, isTrue);
        expect(events, [isA<WalkAutoStarted>()]);
      },
    );

    test('isSessionActive sigue a la actividad', () async {
      expect(autoTracker.isSessionActive, isFalse);
      await autoTracker.start();
      expect(autoTracker.isSessionActive, isTrue);
      await autoTracker.save();
      expect(autoTracker.isSessionActive, isFalse);
    });
  });

  group('etiqueta de la caminata (Automática / Manual)', () {
    test('un inicio manual marca el motor como manual', () async {
      engine.startedAutomatically = true; // resto de una actividad anterior
      await tracker.start();

      expect(engine.startedAutomatically, isFalse);
    });

    test('un inicio automático marca el motor como automático', () async {
      await tracker.startAutomatically();

      expect(engine.startedAutomatically, isTrue);
    });

    test(
      'con una actividad en marcha, un nuevo inicio no cambia la marca',
      () async {
        await tracker.startAutomatically();

        await tracker.start(); // reintento de la persona

        expect(engine.startedAutomatically, isTrue);
      },
    );
  });
}
