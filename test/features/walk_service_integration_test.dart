import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/walk_session.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/services/error_handlers.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/walk_session_supervisor.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/auto_walk_controller.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/supervised_walk_tracker.dart';
import 'package:salud_ulv_app/src/features/services/exercise_notification_text.dart';
import 'package:salud_ulv_app/src/features/services/remote_walk_tracker.dart';
import 'package:salud_ulv_app/src/features/services/walk_service_host.dart';
import 'package:salud_ulv_app/src/features/services/walk_service_protocol.dart';

import '../helpers/fake_pedometer.dart';
import '../helpers/fake_walk_engine.dart';

// UC-202 · la app (RemoteWalkTracker) y el servicio (WalkServiceHost) se
// entienden de punta a punta. Un enlace en memoria hace de canal del plugin y,
// como el real, pasa cada mensaje por JSON: un valor no serializable (NaN, un
// Duration) fallaría aquí igual que fallaría en el teléfono.

class _Link {
  final _toService = <String, StreamController<Map<String, dynamic>?>>{};
  final _toUi = <String, StreamController<Map<String, dynamic>?>>{};

  StreamController<Map<String, dynamic>?> _channel(
    Map<String, StreamController<Map<String, dynamic>?>> side,
    String method,
  ) => side.putIfAbsent(method, StreamController.broadcast);

  /// Como el canal real: lo que viaja es JSON.
  Map<String, dynamic>? _wire(Map<String, dynamic>? args) => args == null
      ? null
      : jsonDecode(jsonEncode(args)) as Map<String, dynamic>;

  late final WalkServiceTransport ui = WalkServiceTransport(
    on: (method) => _channel(_toUi, method).stream,
    invoke: (method, [args]) => _channel(_toService, method).add(_wire(args)),
  );

  late final WalkServiceTransport service = WalkServiceTransport(
    on: (method) => _channel(_toService, method).stream,
    invoke: (method, [args]) => _channel(_toUi, method).add(_wire(args)),
  );
}

class _Fixture {
  _Fixture({
    Duration retryInterval = const Duration(milliseconds: 10),
    Duration restoreTimeout = const Duration(milliseconds: 200),
    Future<bool> Function()? isServiceRunning,
    Future<void> Function()? startService,
    Duration commandTimeout = const Duration(seconds: 12),
    bool withAutoRecording = false,
  }) {
    supervisor = WalkSessionSupervisor(
      engine: engine,
      clock: () => now,
      autoTick: false,
    );
    // Fase 2: con modo automático el rastreador lleva su controlador, que
    // escucha el podómetro falso y abre la actividad a través del propio
    // rastreador (como en el servicio real).
    tracker = SupervisedWalkTracker(
      engine: engine,
      supervisor: supervisor,
      autoRecording: withAutoRecording
          ? AutoWalkController(
              stepSource: pedometer.call,
              startSession: () => tracker.startAutomatically(),
              clock: () => now,
            )
          : null,
    );
    host = WalkServiceHost(
      transport: link.service,
      tracker: tracker,
      onNotification: (data, isTracking) =>
          notifications.add((data: data, isTracking: isTracking)),
      onSessionEnded: () => ended++,
      onSessionStarted: () => started++,
      onAutomaticChanged: automaticChanges.add,
      loadRoute: () async => route,
    );
    remote = RemoteWalkTracker(
      transport: link.ui,
      isServiceRunning: isServiceRunning,
      startService: startService,
      commandTimeout: commandTimeout,
      retryInterval: retryInterval,
      restoreTimeout: restoreTimeout,
    );
  }

  final link = _Link();
  final engine = FakeWalkEngine();
  DateTime now = DateTime(2026, 5, 10, 9, 0);
  late final WalkSessionSupervisor supervisor;
  late final SupervisedWalkTracker tracker;
  late final WalkServiceHost host;
  late final RemoteWalkTracker remote;

  final notifications = <({ExerciseNotificationData data, bool isTracking})>[];
  var ended = 0;

  // Fase 2
  final pedometer = FakePedometer();
  var started = 0;
  final automaticChanges = <bool>[];
  var steps = 0;

  /// Camina `seconds` segundos a 2 pasos/s (para que el modo automático detecte).
  Future<void> walkFor(int seconds) async {
    for (var i = 0; i < seconds; i++) {
      now = now.add(const Duration(seconds: 1));
      steps += 2;
      pedometer.report(steps);
      await pumpEventQueue();
    }
  }

  List<Coordinates>? route = const [
    Coordinates(latitude: 25.67, longitude: -100.31),
    Coordinates(latitude: 25.68, longitude: -100.32),
  ];

  /// Avanza el reloj y la supervisión; luego deja llegar los mensajes.
  Future<void> advance(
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

  /// La app inicia una actividad con el servicio escuchando.
  Future<void> startWalk() async {
    host.attach();
    await remote.start();
    await pumpEventQueue();
  }

  void dispose() {
    host.dispose();
    remote.dispose();
    tracker.dispose();
  }
}

void main() {
  late _Fixture fixture;

  setUp(() => fixture = _Fixture());
  tearDown(() => fixture.dispose());

  group('iniciar', () {
    test('la app recibe confirmación y el motor arranca una vez', () async {
      await fixture.startWalk();

      expect(fixture.engine.count('start'), 1);
      expect(fixture.tracker.isActive, isTrue);
    });

    test('si el servicio tarda en escuchar, la orden se reintenta y se atiende '
        'una sola vez', () async {
      // La app manda la orden antes de que el servicio esté escuchando: los
      // primeros envíos se pierden, como cuando el servicio aún está arrancando.
      final started = fixture.remote.start();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(fixture.engine.count('start'), 0);

      fixture.host.attach();
      await started;
      await pumpEventQueue();

      expect(fixture.engine.count('start'), 1);
    });

    test('sin sesión de usuario, iniciar falla con un error claro', () async {
      fixture.engine.startsSession = false;
      fixture.host.attach();

      await expectLater(
        fixture.remote.start(),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('sesión de usuario'),
          ),
        ),
      );
    });
  });

  group('estado en vivo', () {
    test('cada foto del servicio llega a la app', () async {
      await fixture.startWalk();
      final ticks = <Duration>[];
      fixture.remote.elapsedStream!.listen(ticks.add);

      fixture.engine
        ..stepCount = 12
        ..meters = 9.5
        ..elapsedTime = const Duration(seconds: 8)
        ..currentPoint = const Coordinates(latitude: 25.7, longitude: -100.3);
      fixture.host.publish();
      await pumpEventQueue();

      expect(fixture.remote.steps, 12);
      expect(fixture.remote.distance, 9.5);
      expect(fixture.remote.elapsed, const Duration(seconds: 8));
      expect(fixture.remote.currentLocation?.latitude, 25.7);
      expect(ticks, [const Duration(seconds: 8)]);
    });

    test('valores no finitos del motor no rompen el envío', () async {
      await fixture.startWalk();
      fixture.engine.meters = double.nan;

      expect(fixture.host.publish, returnsNormally);
      await pumpEventQueue();

      expect(fixture.remote.distance, isNull);
    });

    test(
      'si el envío falla, publish no lanza (la notificación sigue)',
      () async {
        // Un host cuyo canal siempre falla, sobre un motor ya iniciado.
        await fixture.startWalk();
        var attempts = 0;
        final failing = WalkServiceHost(
          transport: WalkServiceTransport(
            on: (_) => const Stream<Map<String, dynamic>?>.empty(),
            invoke: (method, [args]) {
              attempts++;
              throw StateError('canal caído');
            },
          ),
          tracker: fixture.tracker,
          onNotification: (data, isTracking) {},
          onSessionEnded: () {},
        );
        addTearDown(failing.dispose);

        expect(failing.publish, returnsNormally);
        expect(attempts, 1, reason: 'lo intentó una vez y lo registró');
      },
    );

    test(
      'la notificación del servicio recibe los datos de la caminata',
      () async {
        await fixture.startWalk();
        fixture.engine
          ..stepCount = 4210
          ..meters = 3400
          ..elapsedTime = const Duration(minutes: 25, seconds: 2);
        fixture.host.publish();

        final last = fixture.notifications.last;
        expect(last.isTracking, isTrue);
        expect(last.data.activity, NotificationActivity.walk);
        expect(last.data.steps, 4210);
        expect(last.data.title, 'Caminata · 3.40 km · 25:02');
      },
    );

    test('el cronómetro de la app no emite estando en pausa', () async {
      await fixture.startWalk();
      final ticks = <Duration>[];
      fixture.remote.elapsedStream!.listen(ticks.add);

      fixture.remote.pause();
      await pumpEventQueue();
      fixture.engine.elapsedTime = const Duration(seconds: 30);
      fixture.host.publish();
      await pumpEventQueue();

      expect(ticks, isEmpty);
    });
  });

  group('órdenes de la persona', () {
    test('pausar y reanudar llegan al motor y se reflejan en la app', () async {
      await fixture.startWalk();

      fixture.remote.pause();
      expect(fixture.remote.pauseReason, WalkPauseReason.user);
      await pumpEventQueue();
      expect(fixture.engine.count('pause'), 1);

      fixture.remote.resume();
      expect(fixture.remote.pauseReason, WalkPauseReason.none);
      await pumpEventQueue();
      expect(fixture.engine.count('resume'), 1);
    });

    test(
      'guardar confirma y el servicio da por terminada la actividad',
      () async {
        await fixture.startWalk();

        await fixture.remote.save();

        expect(fixture.engine.count('save'), 1);
        expect(fixture.ended, 1);
        expect(fixture.tracker.isActive, isFalse);
        expect(fixture.remote.elapsed, Duration.zero);
      },
    );

    test('guardar una actividad muy corta llega como validación', () async {
      await fixture.startWalk();
      fixture.engine.saveError = const ExerciseValidationException('muy corta');

      await expectLater(
        fixture.remote.save(),
        throwsA(
          isA<ExerciseValidationException>().having(
            (error) => error.message,
            'message',
            'muy corta',
          ),
        ),
      );
      expect(fixture.ended, 1);
    });

    test('descartar llega al motor', () async {
      await fixture.startWalk();

      await fixture.remote.discard();

      expect(fixture.engine.count('discard'), 1);
      expect(fixture.ended, 1);
    });

    test('whenIdle espera a que termine un guardado en curso', () async {
      await fixture.startWalk();
      final gate = Completer<void>();
      fixture.engine.saveGate = gate;

      final saving = fixture.remote.save();
      await pumpEventQueue();

      var idle = false;
      unawaited(fixture.host.whenIdle().then((_) => idle = true));
      await pumpEventQueue();
      expect(idle, isFalse, reason: 'el guardado sigue en curso');

      gate.complete();
      await saving;
      await pumpEventQueue();
      expect(idle, isTrue);
    });
  });

  group('cambios automáticos con la app sin intervenir', () {
    test(
      'la pausa por inactividad llega a la app y a la notificación',
      () async {
        await fixture.startWalk();
        final received = <WalkSessionEvent>[];
        fixture.remote.sessionEvents.listen(received.add);

        await fixture.advance(const Duration(minutes: 6));

        expect(received, [isA<WalkAutoPaused>()]);
        expect(fixture.remote.pauseReason, WalkPauseReason.inactivity);

        final notice = fixture.notifications.last;
        expect(notice.isTracking, isFalse);
        expect(
          notice.data.content(isTracking: notice.isTracking),
          startsWith('En pausa por falta de movimiento'),
        );
      },
    );

    test('al volver a caminar se reanuda sola y avisa', () async {
      await fixture.startWalk();
      await fixture.advance(const Duration(minutes: 6));
      final received = <WalkSessionEvent>[];
      fixture.remote.sessionEvents.listen(received.add);

      await fixture.advance(
        const Duration(seconds: 12),
        step: const Duration(seconds: 1),
        eachStep: () => fixture.engine.nativeSteps++,
      );

      expect(received, [isA<WalkAutoResumed>()]);
      expect(fixture.remote.pauseReason, WalkPauseReason.none);
      expect(fixture.engine.count('resume'), 1);
    });

    test(
      'tras 30 min inactiva se guarda sola y el servicio pide cerrarse',
      () async {
        await fixture.startWalk();
        fixture.engine
          ..elapsedTime = const Duration(minutes: 18)
          ..meters = 1500;
        final received = <WalkSessionEvent>[];
        fixture.remote.sessionEvents.listen(received.add);

        await fixture.advance(const Duration(minutes: 31));

        final stopped = received.whereType<WalkAutoStopped>().single;
        expect(stopped.saved, isTrue);
        expect(stopped.reason, WalkStopReason.inactivity);
        expect(stopped.distanceMeters, 1500);
        expect(fixture.engine.count('save'), 1);
        expect(fixture.ended, 1);
        expect(fixture.remote.elapsed, Duration.zero);
      },
    );

    test('a medianoche se guarda sola', () async {
      fixture.now = DateTime(2026, 5, 10, 23, 55);
      await fixture.startWalk();
      final received = <WalkSessionEvent>[];
      fixture.remote.sessionEvents.listen(received.add);

      await fixture.advance(
        const Duration(minutes: 6),
        eachStep: () => fixture.engine.stepCount++,
      );

      expect(
        received.whereType<WalkAutoStopped>().single.reason,
        WalkStopReason.midnight,
      );
      expect(fixture.ended, 1);
    });
  });

  group('retomar al abrir la app', () {
    test('con una actividad en curso devuelve su estado y su ruta', () async {
      await fixture.startWalk();
      fixture.engine
        ..stepCount = 300
        ..meters = 240
        ..elapsedTime = const Duration(minutes: 3);

      final snapshot = await fixture.remote.restore();

      expect(snapshot, isNotNull);
      expect(snapshot!.phase, WalkSessionPhase.tracking);
      expect(snapshot.steps, 300);
      expect(snapshot.elapsed, const Duration(minutes: 3));
      expect(snapshot.route, hasLength(2));
      // Y la app queda con esos datos para mostrarlos de inmediato.
      expect(fixture.remote.steps, 300);
    });

    test('una actividad pausada por inactividad se retoma pausada', () async {
      await fixture.startWalk();
      await fixture.advance(const Duration(minutes: 6));

      final snapshot = await fixture.remote.restore();

      expect(snapshot!.phase, WalkSessionPhase.paused);
      expect(snapshot.pauseReason, WalkPauseReason.inactivity);
    });

    test('sin actividad en curso devuelve null', () async {
      fixture.host.attach();
      expect(await fixture.remote.restore(), isNull);
    });

    test('con el servicio apagado devuelve null sin esperar', () async {
      final off = _Fixture(isServiceRunning: () async => false);
      addTearDown(off.dispose);

      final stopwatch = Stopwatch()..start();
      expect(await off.remote.restore(), isNull);
      expect(stopwatch.elapsedMilliseconds, lessThan(100));
    });

    test('si el servicio no responde, se asume que no hay actividad', () async {
      // El host nunca se conecta.
      expect(await fixture.remote.restore(), isNull);
    });
  });

  group('protocolo', () {
    test('los avisos automáticos sobreviven al viaje', () {
      const stopped = WalkAutoStopped(
        reason: WalkStopReason.midnight,
        saved: true,
        message: 'listo',
        distanceMeters: 1234.5,
        elapsed: Duration(minutes: 20),
      );
      final copy =
          walkEventFromMap(
                jsonDecode(jsonEncode(walkEventToMap(stopped)))
                    as Map<String, dynamic>,
              )
              as WalkAutoStopped;

      expect(copy.reason, WalkStopReason.midnight);
      expect(copy.saved, isTrue);
      expect(copy.message, 'listo');
      expect(copy.distanceMeters, 1234.5);
      expect(copy.elapsed, const Duration(minutes: 20));
      expect(walkEventFromMap({'type': 'paused'}), isA<WalkAutoPaused>());
      expect(walkEventFromMap({'type': 'resumed'}), isA<WalkAutoResumed>());
    });

    test('un aviso desconocido o vacío se ignora', () {
      expect(walkEventFromMap(null), isNull);
      expect(walkEventFromMap({'type': 'otro'}), isNull);
    });

    test('la respuesta conserva el error y la marca de validación', () {
      final ack = WalkAck.fromMap(
        const WalkAck(
          requestId: 'abc',
          ok: false,
          error: 'muy corta',
          isValidation: true,
        ).toMap(),
      );
      expect(ack.requestId, 'abc');
      expect(ack.ok, isFalse);
      expect(ack.isValidation, isTrue);
      expect(ack.error, 'muy corta');
    });
  });

  // ── Fase 2: modo automático entre la app y el servicio ────────────────────

  group('modo automático', () {
    late _Fixture auto;

    setUp(() {
      auto = _Fixture(withAutoRecording: true);
      auto.host.attach();
    });
    tearDown(() => auto.dispose());

    test('la app lo activa en el servicio y recibe confirmación', () async {
      final applied = await auto.remote.setAutomaticRecording(true);

      expect(applied, isTrue);
      expect(auto.remote.automaticRecordingEnabled, isTrue);
      expect(auto.host.automaticEnabled, isTrue);
      expect(auto.automaticChanges, [true]);
      expect(
        auto.pedometer.active,
        1,
        reason: 'el servicio escucha el podómetro',
      );
    });

    test('y lo desactiva', () async {
      await auto.remote.setAutomaticRecording(true);

      final applied = await auto.remote.setAutomaticRecording(false);
      await pumpEventQueue();

      expect(applied, isTrue);
      expect(auto.remote.automaticRecordingEnabled, isFalse);
      expect(auto.host.automaticEnabled, isFalse);
      expect(auto.automaticChanges, [true, false]);
      expect(auto.pedometer.active, 0);
    });

    test('para activarlo arranca el servicio si hace falta', () async {
      var serviceStarted = 0;
      final fixture = _Fixture(
        withAutoRecording: true,
        startService: () async => serviceStarted++,
      );
      addTearDown(fixture.dispose);
      fixture.host.attach();

      await fixture.remote.setAutomaticRecording(true);

      expect(serviceStarted, 1);
    });

    test('si el servicio tarda en escuchar, la orden se reintenta', () async {
      final fixture = _Fixture(withAutoRecording: true);
      addTearDown(fixture.dispose);

      // La orden sale antes de que el servicio esté escuchando.
      final applied = fixture.remote.setAutomaticRecording(true);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(fixture.host.automaticEnabled, isFalse);

      fixture.host.attach();

      expect(await applied, isTrue);
      expect(fixture.host.automaticEnabled, isTrue);
      expect(fixture.automaticChanges, [true], reason: 'se atendió una vez');
    });

    test('sin respuesta del servicio no se da por activado', () async {
      final fixture = _Fixture(
        withAutoRecording: true,
        commandTimeout: const Duration(milliseconds: 80),
      );
      addTearDown(fixture.dispose); // el servicio nunca escucha

      final applied = await fixture.remote.setAutomaticRecording(true);

      expect(applied, isFalse);
      expect(fixture.remote.automaticRecordingEnabled, isFalse);
    });

    test('desactivarlo con el servicio apagado no manda nada', () async {
      final fixture = _Fixture(
        withAutoRecording: true,
        isServiceRunning: () async => false,
      );
      addTearDown(fixture.dispose);
      fixture.host.attach();
      await fixture.remote.setAutomaticRecording(true);
      expect(fixture.host.automaticEnabled, isTrue);

      expect(await fixture.remote.setAutomaticRecording(false), isTrue);

      expect(fixture.remote.automaticRecordingEnabled, isFalse);
      expect(
        fixture.host.automaticEnabled,
        isTrue,
        reason: 'sin servicio en marcha no hay a quién avisar',
      );
    });

    test(
      'el servicio también puede activarlo por su cuenta (al arrancar)',
      () async {
        final applied = await auto.host.setAutomatic(true);

        expect(applied, isTrue);
        expect(auto.host.automaticEnabled, isTrue);
        expect(auto.automaticChanges, [true]);
      },
    );

    test('una caminata que empieza sola llega a la app como aviso', () async {
      final events = <WalkSessionEvent>[];
      auto.remote.sessionEvents.listen(events.add);
      await auto.remote.setAutomaticRecording(true);

      await auto.walkFor(15);

      expect(auto.tracker.isActive, isTrue);
      expect(events, [isA<WalkAutoStarted>()]);
      expect(auto.remote.isSessionActive, isTrue);
      expect(
        auto.started,
        1,
        reason: 'el servicio se entera para el wake lock',
      );
    });

    test(
      'el aviso de inicio basta para saber que hay actividad, sin esperar el '
      'primer estado',
      () async {
        final fixture = _Fixture();
        addTearDown(fixture.dispose);

        fixture.link.service.invoke(
          WalkServiceMessages.event,
          walkEventToMap(const WalkAutoStarted()),
        );
        await pumpEventQueue();

        expect(fixture.remote.isSessionActive, isTrue);
        expect(fixture.remote.pauseReason, WalkPauseReason.none);
      },
    );

    test(
      'la app ve la actividad iniciada sola (estado cada segundo)',
      () async {
        await auto.remote.setAutomaticRecording(true);
        await auto.walkFor(15);
        auto.engine.elapsedTime = const Duration(seconds: 7);
        auto.engine.stepCount = 12;

        auto.host.publish();
        await pumpEventQueue();

        expect(auto.remote.steps, 12);
        expect(auto.remote.elapsed, const Duration(seconds: 7));
      },
    );

    test('al abrir la app retoma la caminata que empezó sola', () async {
      await auto.remote.setAutomaticRecording(true);
      await auto.walkFor(15);

      final snapshot = await auto.remote.restore();

      expect(snapshot, isNotNull);
      expect(snapshot!.phase, WalkSessionPhase.tracking);
      expect(auto.remote.isSessionActive, isTrue);
    });

    test(
      'la actividad iniciada sola se detiene sola y la app se entera',
      () async {
        final events = <WalkSessionEvent>[];
        auto.remote.sessionEvents.listen(events.add);
        await auto.remote.setAutomaticRecording(true);
        await auto.walkFor(15);

        await auto.advance(const Duration(minutes: 31));

        expect(events.whereType<WalkAutoStopped>(), hasLength(1));
        expect(auto.ended, 1);
        expect(auto.remote.isSessionActive, isFalse);
      },
    );

    test(
      'tras detenerse sola, la siguiente caminata abre otra actividad',
      () async {
        await auto.remote.setAutomaticRecording(true);
        await auto.walkFor(15);
        await auto.advance(const Duration(minutes: 31));
        expect(auto.tracker.isActive, isFalse);
        auto.engine.calls.clear();

        await auto.walkFor(15);

        expect(auto.tracker.isActive, isTrue);
        expect(auto.engine.count('start'), 1);
        expect(auto.started, 2);
      },
    );

    test(
      'iniciar a mano con el modo activo no deja dos oyentes del podómetro',
      () async {
        await auto.remote.setAutomaticRecording(true);
        expect(auto.pedometer.active, 1);

        await auto.remote.start();
        await pumpEventQueue();

        expect(auto.pedometer.maxActive, 1);
        expect(auto.started, 1);
      },
    );

    test('guardar a mano con el modo activo vuelve a escuchar', () async {
      await auto.remote.setAutomaticRecording(true);
      await auto.remote.start();
      await pumpEventQueue();

      await auto.remote.save();
      await pumpEventQueue();

      expect(auto.pedometer.active, 1);
      expect(auto.host.automaticEnabled, isTrue);
    });
  });

  group('protocolo del modo automático', () {
    test('el aviso de inicio viaja y se reconstruye', () {
      final map = walkEventToMap(const WalkAutoStarted());
      expect(map, {'type': 'started'});
      expect(walkEventFromMap(map), isA<WalkAutoStarted>());
    });
  });
}
