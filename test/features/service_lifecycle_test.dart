import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/features/services/service_lifecycle.dart';

// Arranque y parada del servicio en segundo plano.

void main() {
  group('ServiceStopGuard', () {
    test('sin nuevas peticiones se puede cerrar', () {
      final guard = ServiceStopGuard();

      expect(guard.canStop(guard.ticket), isTrue);
    });

    test('una petición nueva anula el cierre pendiente', () {
      final guard = ServiceStopGuard();
      final ticket = guard.ticket;

      expect(guard.keepAlive(), isTrue);
      expect(guard.canStop(ticket), isFalse);
    });

    test('cerrándose ya no confirma ni vuelve a cerrar', () {
      final guard = ServiceStopGuard()..markStopping();

      expect(guard.keepAlive(), isFalse);
      expect(guard.canStop(guard.ticket), isFalse);
    });
  });

  group('ensureServiceReady', () {
    const retry = Duration(milliseconds: 5);

    test('arranca el servicio apagado y espera su respuesta', () async {
      final ready = Completer<void>();
      var running = false;
      var starts = 0;
      var pings = 0;

      final result = await ensureServiceReady(
        isRunning: () async => running,
        start: () async {
          starts++;
          running = true;
        },
        // Las primeras órdenes se pierden: aún no escucha.
        ping: () {
          if (++pings == 3) ready.complete();
        },
        ready: ready.future,
        retryEvery: retry,
      );

      expect(result, isTrue);
      expect(starts, 1);
      expect(pings, 3);
    });

    test('si el anterior se cierra mientras espera, arranca otro', () async {
      final ready = Completer<void>();
      var running = true; // el anterior, cerrándose
      var starts = 0;

      final result = await ensureServiceReady(
        isRunning: () async => running,
        start: () async {
          starts++;
          running = true;
        },
        ping: () {
          if (starts == 0) {
            running = false; // termina de cerrarse sin responder
          } else if (!ready.isCompleted) {
            ready.complete();
          }
        },
        ready: ready.future,
        retryEvery: retry,
      );

      expect(result, isTrue);
      expect(starts, 1);
    });

    test('sin respuesta se rinde al agotar el tiempo', () async {
      final result = await ensureServiceReady(
        isRunning: () async => true,
        start: () async {},
        ping: () {},
        ready: Completer<void>().future,
        retryEvery: retry,
        timeout: const Duration(milliseconds: 30),
      );

      expect(result, isFalse);
    });
  });
}
