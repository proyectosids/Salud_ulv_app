import 'dart:async';
import 'dart:math' as math;

import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';

/// Podómetro falso con la misma restricción que el canal nativo: un solo
/// oyente activo a la vez. Cada llamada es una suscripción nueva (como cada
/// `receiveBroadcastStream()` del canal real).
class FakePedometer {
  int active = 0;
  int maxActive = 0;
  int listens = 0;
  StreamController<PlatformStepReading>? _controller;

  Stream<PlatformStepReading> call() {
    final controller = StreamController<PlatformStepReading>(
      onListen: () {
        active++;
        listens++;
        maxActive = math.max(maxActive, active);
      },
      onCancel: () async {
        await Future<void>.delayed(
          Duration.zero,
        ); // la cancelación nativa tarda
        active--;
      },
    );
    _controller = controller;
    return controller.stream;
  }

  void report(int steps) {
    _controller?.add(
      PlatformStepReading(
        counterAvailable: true,
        detectorAvailable: true,
        confirmedSteps: steps,
        liveSteps: steps,
      ),
    );
  }

  void fail() => _controller?.addError(StateError('sin podómetro'));
}
