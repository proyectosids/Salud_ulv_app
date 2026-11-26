// UC-202 · SUPERVISIÓN DE LA CAMINATA (archivo nuevo)
//
// Vigila una caminata en curso y aplica las reglas de [WalkSessionPolicy]
// sobre el motor real: la pausa cuando no hay movimiento, la reanuda cuando
// la persona vuelve a caminar y la detiene y guarda tras una inactividad larga
// o al cambiar el día. Avisa de cada cambio por [events].
//
// No conoce sensores ni base de datos: solo habla con [IWalkSessionEngine].
// Corre en el mismo lugar que el motor (servicio en segundo plano en Android,
// la app en iOS), de modo que sigue funcionando con la app cerrada.
//
// Un solo "tick" por segundo basta: [tick] se llama desde un temporizador
// propio y, en las pruebas, a mano con un reloj falso.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/models/walk_session.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/services/error_handlers.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/walk_movement_monitor.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/walk_session_policy.dart';

class WalkSessionSupervisor {
  WalkSessionSupervisor({
    required this.engine,
    DateTime Function()? clock,
    WalkSessionRules rules = const WalkSessionRules(),
    WalkMovementMonitor? monitor,
    this.tickInterval = const Duration(seconds: 1),
    this.autoTick = true,
  }) : _clock = clock ?? DateTime.now,
       _policy = WalkSessionPolicy(rules: rules),
       _monitor = monitor ?? WalkMovementMonitor();

  final IWalkSessionEngine engine;
  final Duration tickInterval;

  /// false en las pruebas: el reloj y los ticks los controla la prueba.
  final bool autoTick;

  final DateTime Function() _clock;
  final WalkSessionPolicy _policy;
  final WalkMovementMonitor _monitor;
  final StreamController<WalkSessionEvent> _events =
      StreamController<WalkSessionEvent>.broadcast();

  Timer? _ticker;

  /// true mientras la supervisión guarda o descarta por su cuenta.
  bool _busy = false;

  Stream<WalkSessionEvent> get events => _events.stream;
  WalkPauseReason get pauseReason => _policy.pauseReason;
  bool get isActive => _policy.isActive;

  // ── Órdenes de la persona ─────────────────────────────────────────────

  /// [automatic]: la inició el modo automático al detectar movimiento (no la
  /// persona); se avisa con [WalkAutoStarted] para que la pantalla lo refleje.
  Future<void> start({bool automatic = false}) async {
    if (_policy.isActive) return; // un reintento no abre otra actividad

    await engine.start();
    // Sin sesión de usuario el motor no arranca (igual que antes): no hay nada
    // que vigilar.
    if (!engine.isRunning) return;

    _policy.begin(_clock());
    _resetMonitor();
    _startTicker();
    if (automatic) _events.add(const WalkAutoStarted());
  }

  void pauseByUser() {
    if (!_policy.isActive || _busy) return;
    // Si ya estaba pausada por inactividad el motor ya está en pausa: pausarlo
    // otra vez exigiría reanudarlo dos veces.
    if (_policy.pauseReason == WalkPauseReason.none) engine.pause();
    _policy.pausedByUser();
  }

  void resumeByUser() {
    if (!_policy.isActive || _busy) return;
    if (_policy.pauseReason == WalkPauseReason.none) return;
    engine.resume();
    _policy.resumed(_clock());
    _resetMonitor();
  }

  /// Guarda la actividad. Si el motor la rechaza (muy corta) lanza
  /// [ExerciseValidationException]; la sesión termina en cualquier caso.
  Future<void> save() => _finish(engine.save);

  Future<void> discard() => _finish(engine.discard);

  Future<void> _finish(Future<void> Function() action) async {
    if (!_policy.isActive) return;
    _busy = true;
    try {
      await action();
    } finally {
      _endSession();
      _busy = false;
    }
  }

  // ── Vigilancia ────────────────────────────────────────────────────────

  Future<void> tick() async {
    if (!_policy.isActive || _busy) return;
    try {
      final now = _clock();
      var movementWhilePaused = false;

      switch (_policy.pauseReason) {
        case WalkPauseReason.none:
          final moved = _monitor.observe(
            steps: engine.steps ?? 0,
            distanceMeters: engine.distance ?? 0,
          );
          if (moved) _policy.markMovement(now);
        case WalkPauseReason.inactivity:
          movementWhilePaused = _monitor.observePausedSteps(
            engine.platformLiveSteps,
            now,
          );
        case WalkPauseReason.user:
          break;
      }

      switch (_policy.evaluate(now, movementWhilePaused: movementWhilePaused)) {
        case WalkPolicyAction.none:
          break;
        case WalkPolicyAction.pauseForInactivity:
          engine.pause();
          _policy.pausedForInactivity();
          _monitor.clearBurst();
          _events.add(const WalkAutoPaused());
        case WalkPolicyAction.resume:
          engine.resume();
          _policy.resumed(now);
          _resetMonitor();
          _events.add(const WalkAutoResumed());
        case WalkPolicyAction.stopForInactivity:
          await _autoStop(WalkStopReason.inactivity);
        case WalkPolicyAction.stopAtMidnight:
          await _autoStop(WalkStopReason.midnight);
      }
    } catch (error, stackTrace) {
      // Un fallo de la supervisión nunca debe tumbar el registro.
      debugPrint('Walk supervision tick failed: $error\n$stackTrace');
    }
  }

  Future<void> _autoStop(WalkStopReason reason) async {
    _busy = true;
    final WalkAutoStopped event;
    try {
      event = await _saveForAutoStop(reason);
    } finally {
      _endSession();
      _busy = false;
    }
    _events.add(event);
  }

  /// Guarda la actividad y resume el resultado en un aviso. Nunca lanza.
  Future<WalkAutoStopped> _saveForAutoStop(WalkStopReason reason) async {
    // Se leen antes de guardar: al terminar el motor se reinicia.
    final elapsed = engine.elapsed;
    final distance = engine.distance;
    try {
      await engine.save();
      return WalkAutoStopped(
        reason: reason,
        saved: true,
        distanceMeters: distance,
        elapsed: elapsed,
      );
    } on ExerciseValidationException catch (error) {
      // El motor ya descartó la actividad por ser demasiado corta.
      return WalkAutoStopped(
        reason: reason,
        saved: false,
        message: error.message,
      );
    } catch (error, stackTrace) {
      debugPrint('Walk auto-stop failed: $error\n$stackTrace');
      // Que no queden el GPS y los sensores encendidos sin nadie al mando.
      try {
        await engine.stopAndSave();
      } catch (_) {}
      return WalkAutoStopped(
        reason: reason,
        saved: false,
        message: 'No se pudo guardar la actividad',
      );
    }
  }

  // ── Interno ───────────────────────────────────────────────────────────

  void _resetMonitor() => _monitor.reset(
    steps: engine.steps ?? 0,
    distanceMeters: engine.distance ?? 0,
  );

  void _startTicker() {
    _ticker?.cancel();
    if (!autoTick) return;
    _ticker = Timer.periodic(tickInterval, (_) => unawaited(tick()));
  }

  void _endSession() {
    _policy.end();
    _monitor.clearBurst();
    _ticker?.cancel();
    _ticker = null;
  }

  void dispose() {
    _ticker?.cancel();
    _ticker = null;
    _events.close();
  }
}
