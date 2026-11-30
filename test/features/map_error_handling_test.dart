// Errores de red de los mapas.

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/map_error_handling.dart';

void main() {
  test('solo los fallos de red de un servidor de mapas se atienden', () {
    expect(
      isMapNetworkError(
        const SocketException("Failed host lookup: 'tiles.openfreemap.org'"),
      ),
      isTrue,
    );
    expect(
      isMapNetworkError(
        TimeoutException('No answer from https://tiles.openfreemap.org/planet'),
      ),
      isTrue,
    );
    expect(
      isMapNetworkError(const SocketException("Failed host lookup: 'mi-api'")),
      isFalse,
    );
    expect(isMapNetworkError(StateError('tiles.openfreemap.org')), isFalse);
  });

  test('los fallos separados en el tiempo no se acumulan', () async {
    var now = DateTime(2026);
    var lost = 0;
    final monitor = MapConnectionMonitor(
      onLost: () => lost++,
      isReachable: () async => false,
      now: () => now,
    );

    await monitor.reportError();
    now = now.add(MapConnectionMonitor.window + const Duration(seconds: 1));
    await monitor.reportError();
    expect(lost, 0);

    await monitor.reportError();
    expect(lost, 1);
  });

  test('ya cerrado no avisa', () async {
    var lost = 0;
    final answer = Completer<bool>();
    final monitor = MapConnectionMonitor(
      onLost: () => lost++,
      isReachable: () => answer.future,
    );

    await monitor.reportError();
    final checking = monitor.reportError();
    monitor.dispose();
    answer.complete(false);
    await checking;
    expect(lost, 0);
  });
}
