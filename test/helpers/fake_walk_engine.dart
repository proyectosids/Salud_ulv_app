import 'dart:async';

import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/services/error_handlers.dart';

/// Motor de caminata falso para probar la supervisión, el servicio y la app sin
/// sensores ni base de datos. Todo lo que el motor real calcula se fija a mano.
class FakeWalkEngine implements IWalkSessionEngine, IAutoRecordedEngine {
  @override
  bool startedAutomatically = false;

  bool running = false;

  /// false = start() no abre sesión (como cuando no hay usuario).
  bool startsSession = true;
  int stepCount = 0;
  double meters = 0;
  int nativeSteps = 0;
  Duration elapsedTime = Duration.zero;
  Coordinates? startPoint;
  Coordinates? currentPoint;

  /// Si se asigna, save() lo lanza (tras cerrar la sesión si es de validación).
  Object? saveError;

  /// Si se asigna, save() espera a que se complete (simula un guardado lento).
  Completer<void>? saveGate;

  /// Se ejecuta al abrir la sesión (p. ej. para ver qué oyentes del podómetro
  /// existen justo cuando el motor abre el suyo).
  void Function()? onStart;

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
  Coordinates? get startLocation => startPoint;
  @override
  Coordinates? get currentLocation => currentPoint;
  @override
  bool get isRunning => running;
  @override
  int get platformLiveSteps => nativeSteps;

  @override
  Future<void> start() async {
    calls.add('start');
    onStart?.call();
    running = startsSession;
  }

  @override
  void pause() => calls.add('pause');

  @override
  void resume() => calls.add('resume');

  @override
  Future<void> save() async {
    calls.add('save');
    await saveGate?.future;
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
