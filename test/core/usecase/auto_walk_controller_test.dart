import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/auto_walk_detector.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/auto_walk_controller.dart';

import '../../helpers/fake_pedometer.dart';

// UC-202 · controlador del modo automático: cuándo escucha el podómetro, cuándo
// inicia la caminata y, sobre todo, que nunca haya dos oyentes a la vez.

void main() {
  late FakePedometer pedometer;
  late DateTime now;
  late int starts;
  late List<int> activeWhenStarting;
  late bool sessionStartsOk;
  late bool allowed;
  late List<bool> listeningChanges;
  late AutoWalkController controller;
  var steps = 0;

  AutoWalkController build({
    Duration retryAfterFailedStart = const Duration(milliseconds: 40),
    Duration sensorRetryInterval = const Duration(milliseconds: 40),
  }) {
    return AutoWalkController(
      stepSource: pedometer.call,
      startSession: () async {
        starts++;
        activeWhenStarting.add(pedometer.active);
        return sessionStartsOk;
      },
      canStart: () => allowed,
      onListeningChanged: listeningChanges.add,
      clock: () => now,
      detector: AutoWalkDetector(),
      retryAfterFailedStart: retryAfterFailedStart,
      sensorRetryInterval: sensorRetryInterval,
    );
  }

  setUp(() {
    pedometer = FakePedometer();
    now = DateTime(2026, 5, 10, 9, 0);
    starts = 0;
    steps = 0;
    activeWhenStarting = [];
    sessionStartsOk = true;
    allowed = true;
    listeningChanges = [];
    controller = build();
  });

  tearDown(() async => controller.dispose());

  // Camina `seconds` segundos a 2 pasos/s, avanzando el reloj falso.
  Future<void> walkFor(int seconds) async {
    for (var i = 0; i < seconds; i++) {
      now = now.add(const Duration(seconds: 1));
      steps += 2;
      pedometer.report(steps);
      await pumpEventQueue();
    }
  }

  // Deja pasar tiempo real (para los temporizadores cortos).
  Future<void> wait([int milliseconds = 120]) =>
      Future<void>.delayed(Duration(milliseconds: milliseconds));

  group('escucha', () {
    test('desactivado no escucha nada', () async {
      expect(controller.isEnabled, isFalse);
      expect(controller.isListening, isFalse);
      expect(pedometer.listens, 0);
    });

    test(
      'al activarlo empieza a escuchar y al desactivarlo deja de hacerlo',
      () async {
        await controller.setEnabled(true);
        expect(controller.isListening, isTrue);
        expect(pedometer.active, 1);

        await controller.setEnabled(false);
        expect(controller.isListening, isFalse);
        await pumpEventQueue();
        expect(pedometer.active, 0);
        expect(listeningChanges, [true, false]);
      },
    );

    test('activarlo dos veces no abre dos suscripciones', () async {
      await controller.setEnabled(true);
      await controller.setEnabled(true);
      expect(pedometer.listens, 1);
    });

    test('desactivado ignora el movimiento', () async {
      await walkFor(30);
      expect(starts, 0);
    });
  });

  group('detección', () {
    test('al detectar una caminata inicia la actividad una sola vez', () async {
      await controller.setEnabled(true);
      await walkFor(30);

      expect(starts, 1);
    });

    test('suelta el podómetro ANTES de iniciar la actividad', () async {
      await controller.setEnabled(true);
      await walkFor(15);

      // Cuando la sesión abre su propio oyente, el del controlador ya no existe.
      expect(activeWhenStarting, [0]);
      expect(controller.isListening, isFalse);
    });

    test('con la actividad en marcha no vuelve a escuchar', () async {
      await controller.setEnabled(true);
      await walkFor(15);
      await walkFor(60);

      expect(starts, 1);
      expect(pedometer.listens, 1);
    });

    test(
      'al terminar la actividad vuelve a escuchar y puede iniciar otra',
      () async {
        await controller.setEnabled(true);
        await walkFor(15);
        expect(starts, 1);

        await controller.sessionEnded();
        expect(controller.isListening, isTrue);

        await walkFor(30);
        expect(starts, 2);
        expect(pedometer.maxActive, 1);
      },
    );

    test(
      'con otra actividad en curso se ignora y se sigue escuchando',
      () async {
        allowed = false;
        await controller.setEnabled(true);
        await walkFor(30);

        expect(starts, 0);
        expect(controller.isListening, isTrue);

        allowed = true;
        await walkFor(30);
        expect(starts, 1);
      },
    );
  });

  group('cuando no se pudo iniciar', () {
    test('sin sesión de usuario espera antes de reintentar', () async {
      sessionStartsOk = false;
      await controller.setEnabled(true);
      await walkFor(15);

      expect(starts, 1);
      expect(controller.isListening, isFalse, reason: 'en espera');

      await wait();
      expect(controller.isListening, isTrue, reason: 'pasó la espera');
    });

    test('un error al iniciar no tumba el controlador', () async {
      controller = AutoWalkController(
        stepSource: pedometer.call,
        startSession: () async => throw StateError('falló'),
        clock: () => now,
        retryAfterFailedStart: const Duration(milliseconds: 40),
      );
      await controller.setEnabled(true);
      await walkFor(15);

      expect(controller.isListening, isFalse);
      await wait();
      expect(controller.isListening, isTrue);
    });
  });

  group('actividad iniciada a mano', () {
    test('sessionStarted suelta el podómetro', () async {
      await controller.setEnabled(true);
      await controller.sessionStarted();

      expect(controller.isListening, isFalse);
      await pumpEventQueue();
      expect(pedometer.active, 0);
    });

    test('sessionEnded lo vuelve a tomar', () async {
      await controller.setEnabled(true);
      await controller.sessionStarted();
      await controller.sessionEnded();

      expect(controller.isListening, isTrue);
      expect(pedometer.maxActive, 1);
    });

    test(
      'tras detenerla a mano espera una pausa antes de iniciar otra',
      () async {
        await controller.setEnabled(true);
        await controller.sessionStarted();
        await controller.sessionEnded(requireCalm: true);

        // La persona sigue caminando: no se inicia nada.
        await walkFor(120);
        expect(starts, 0);

        // Se queda quieta 5 min y luego vuelve a caminar.
        now = now.add(const Duration(minutes: 5));
        await walkFor(30);
        expect(starts, 1);
      },
    );

    test('sin pedir calma, iniciar otra es inmediato', () async {
      await controller.setEnabled(true);
      await controller.sessionStarted();
      await controller.sessionEnded();

      await walkFor(15);
      expect(starts, 1);
    });

    test('desactivar el modo no interrumpe la actividad en curso', () async {
      await controller.setEnabled(true);
      await walkFor(15); // inicia
      await controller.setEnabled(false);
      await controller.sessionEnded();

      expect(controller.isListening, isFalse);
      await walkFor(30);
      expect(starts, 1);
    });
  });

  group('errores del podómetro', () {
    test('deja de escuchar y reintenta más tarde', () async {
      await controller.setEnabled(true);
      pedometer.fail();
      await pumpEventQueue();

      expect(controller.isListening, isFalse);
      await wait();
      expect(controller.isListening, isTrue);
      expect(pedometer.listens, 2);
    });

    test('desactivar el modo cancela la espera pendiente', () async {
      await controller.setEnabled(true);
      pedometer.fail();
      await pumpEventQueue();
      await controller.setEnabled(false);

      await wait();
      expect(controller.isListening, isFalse);
    });
  });

  test('dispose libera el podómetro y no deja nada a medias', () async {
    await controller.setEnabled(true);
    await controller.dispose();
    await pumpEventQueue();

    expect(controller.isListening, isFalse);
    expect(pedometer.active, 0);

    await controller.setEnabled(true); // ya no hace nada
    expect(controller.isListening, isFalse);
  });

  test('nunca hay más de un oyente del podómetro a la vez', () async {
    await controller.setEnabled(true);
    await walkFor(15);
    await controller.sessionEnded();
    await controller.sessionStarted();
    await controller.sessionEnded(requireCalm: true);
    await controller.setEnabled(false);
    await controller.setEnabled(true);
    await pumpEventQueue();

    expect(pedometer.maxActive, 1);
  });
}
