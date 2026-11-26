// UC-202 · CONTROLADOR DEL MODO AUTOMÁTICO (archivo nuevo)
//
// Con el modo automático activado y SIN ninguna caminata en curso, escucha el
// podómetro del sistema y, cuando [AutoWalkDetector] ve que la persona camina
// de verdad, inicia la actividad por su cuenta. Cuando la actividad termina
// (se guardó, se descartó o la detuvo la supervisión), vuelve a escuchar para
// abrir la siguiente.
//
// Corre en el mismo sitio que el motor de la caminata: dentro del servicio en
// segundo plano en Android (sigue con la app cerrada) y dentro de la app en iOS.
//
// El podómetro del sistema admite UN solo oyente a la vez (cada canal nativo
// tiene un único receptor: un segundo oyente le quita los eventos al primero y,
// al cancelar, cancelaría también al otro). Por eso este controlador escucha
// solo cuando no hay sesión, y SUELTA el podómetro —esperando a que se libere—
// antes de que cualquier sesión (automática o manual) abra el suyo.
//
// Dart puro: la fuente de pasos, el inicio de la sesión y el reloj se inyectan.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/auto_walk_detector.dart';

class AutoWalkController {
  AutoWalkController({
    required this._stepSource,
    required this._startSession,
    this._canStart,
    this._onListeningChanged,
    DateTime Function()? clock,
    AutoWalkDetector? detector,
    this.retryAfterFailedStart = const Duration(minutes: 2),
    this.sensorRetryInterval = const Duration(minutes: 15),
  }) : _clock = clock ?? DateTime.now,
       _detector = detector ?? AutoWalkDetector();

  /// Nueva suscripción al podómetro cada vez que empieza a escuchar.
  final Stream<PlatformStepReading> Function() _stepSource;

  /// Inicia la caminata. Devuelve true si de verdad quedó una sesión en marcha
  /// (sin usuario con sesión iniciada el motor no arranca).
  final Future<bool> Function() _startSession;

  /// false = hay otra actividad en curso y no debe iniciarse una caminata.
  final bool Function()? _canStart;

  /// Avisa cuando empieza o deja de escuchar (iOS lo usa para mantener viva la
  /// app en segundo plano solo mientras espera movimiento).
  final void Function(bool listening)? _onListeningChanged;

  final DateTime Function() _clock;
  final AutoWalkDetector _detector;

  /// Espera tras un intento fallido de iniciar (p. ej. sin sesión de usuario),
  /// para no reintentar a cada ráfaga de pasos.
  final Duration retryAfterFailedStart;

  /// Espera tras un error del podómetro antes de volver a intentar.
  final Duration sensorRetryInterval;

  bool _enabled = false;
  bool _sessionActive = false;
  bool _coolingDown = false;
  bool _requireCalmOnNextListen = false;
  bool _disposed = false;
  StreamSubscription<PlatformStepReading>? _subscription;
  Timer? _cooldownTimer;

  /// Las órdenes se atienden una a una: suscribir y cancelar no deben pisarse.
  Future<void> _queue = Future<void>.value();

  /// La persona activó el modo automático.
  bool get isEnabled => _enabled;

  /// Está escuchando el podómetro ahora mismo.
  bool get isListening => _subscription != null;

  /// Activa o desactiva el modo. Al desactivarlo deja de escuchar, pero una
  /// caminata que ya esté en curso sigue hasta que termine.
  Future<void> setEnabled(bool enabled) {
    return _enqueue(() async {
      _enabled = enabled;
      if (!enabled) _clearCooldown();
      await _reconcile();
    });
  }

  /// Alguien (la persona, a mano) va a iniciar o ya inició una caminata: se
  /// suelta el podómetro para que el motor use el suyo.
  Future<void> sessionStarted() {
    return _enqueue(() async {
      _sessionActive = true;
      await _reconcile();
    });
  }

  /// La caminata terminó. Vuelve a escuchar si el modo sigue activo.
  ///
  /// [requireCalm]: la persona acaba de detenerla a mano y probablemente sigue
  /// caminando; no se inicia otra hasta que haya una pausa sin pasos.
  Future<void> sessionEnded({bool requireCalm = false}) {
    return _enqueue(() async {
      _sessionActive = false;
      if (requireCalm) _requireCalmOnNextListen = true;
      await _reconcile();
    });
  }

  Future<void> dispose() async {
    _disposed = true;
    _clearCooldown();
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
  }

  // ── Interno ───────────────────────────────────────────────────────────

  Future<void> _enqueue(Future<void> Function() action) {
    final next = _queue.then((_) async {
      if (_disposed) return;
      try {
        await action();
      } catch (error, stackTrace) {
        // Un fallo aquí nunca debe tumbar el servicio ni el registro manual.
        debugPrint('Automatic walk control failed: $error\n$stackTrace');
      }
    });
    _queue = next;
    return next;
  }

  /// Hace coincidir "escuchando o no" con lo que toca ahora.
  Future<void> _reconcile() async {
    final shouldListen = _enabled && !_sessionActive && !_coolingDown;

    if (shouldListen && _subscription == null) {
      _detector.reset(requireCalm: _requireCalmOnNextListen, now: _clock());
      _requireCalmOnNextListen = false;
      _subscription = _stepSource().listen(_onReading, onError: _onError);
      _onListeningChanged?.call(true);
    } else if (!shouldListen && _subscription != null) {
      final subscription = _subscription!;
      _subscription = null;
      await subscription.cancel(); // el podómetro queda libre al terminar
      _onListeningChanged?.call(false);
    }
  }

  void _onReading(PlatformStepReading reading) {
    if (!_detector.observe(reading.liveSteps, _clock())) return;
    unawaited(_enqueue(_onWalkDetected));
  }

  Future<void> _onWalkDetected() async {
    // Ya no aplica: otra orden llegó antes y se dejó de escuchar.
    if (!_enabled || _sessionActive || _subscription == null) return;

    if (!(_canStart?.call() ?? true)) {
      // Hay otra actividad en curso: se ignora y se sigue escuchando.
      _detector.reset();
      return;
    }

    // Se suelta el podómetro antes de iniciar: el motor abrirá el suyo.
    _sessionActive = true;
    await _reconcile();

    var started = false;
    try {
      started = await _startSession();
    } catch (error, stackTrace) {
      debugPrint('Automatic walk start failed: $error\n$stackTrace');
    }

    if (!started) {
      _sessionActive = false;
      _startCooldown(retryAfterFailedStart);
      await _reconcile();
    }
  }

  void _onError(Object error, StackTrace stackTrace) {
    // Sin podómetro o sin permiso de actividad física. Se deja de escuchar un
    // rato (así no se insiste a cada instante) y se reintenta más tarde, por si
    // la persona concede el permiso.
    debugPrint('Automatic walk detection: step sensor error: $error');
    unawaited(
      _enqueue(() async {
        _startCooldown(sensorRetryInterval);
        await _reconcile();
      }),
    );
  }

  void _startCooldown(Duration duration) {
    _cooldownTimer?.cancel();
    _coolingDown = true;
    _cooldownTimer = Timer(duration, () {
      _coolingDown = false;
      _cooldownTimer = null;
      unawaited(_enqueue(_reconcile));
    });
  }

  void _clearCooldown() {
    _cooldownTimer?.cancel();
    _cooldownTimer = null;
    _coolingDown = false;
  }
}
