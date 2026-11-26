// UC-202 · CAMINATA CONTROLADA A DISTANCIA (archivo nuevo)
//
// Rastreador de caminata para la interfaz en Android. El motor real vive en el
// servicio en segundo plano (ver WalkServiceHost); este objeto solo manda las
// órdenes y refleja el estado que el servicio le envía cada segundo.
//
// Implementa la misma interfaz que el rastreador local (IExerciseTrackUseCase,
// IStepTrackable, ILocationTrackable), así que ExerciseTrackingBloc lo usa sin
// saber la diferencia. Además:
//  • IAutoSessionTrackable: reenvía las pausas / reanudaciones / detenciones
//    automáticas que decide el servicio, incluso las ocurridas con la app
//    cerrada.
//  • IBackgroundHostedTracker: al abrir la app pregunta si ya hay una
//    actividad en curso para retomarla en pantalla.
//  • IAutoRecordable (Fase 2): activa y desactiva el modo automático del
//    servicio, arrancándolo si hace falta.
//
// Los datos que expone ("distance", "steps"...) son los de la última foto
// recibida: pueden tener hasta un segundo de retraso.

import 'dart:async';

import 'package:salud_ulv_app/src/core/models/walk_session.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/services/error_handlers.dart';
import 'package:salud_ulv_app/src/features/services/walk_service_protocol.dart';
import 'package:uuid/uuid.dart';

class RemoteWalkTracker
    implements
        IExerciseTrackUseCase,
        IStepTrackable,
        ILocationTrackable,
        IAutoSessionTrackable,
        IBackgroundHostedTracker,
        IAutoRecordable {
  RemoteWalkTracker({
    required WalkServiceTransport transport,
    this._isServiceRunning,
    this._startService,
    this.commandTimeout = const Duration(seconds: 12),
    this.retryInterval = const Duration(milliseconds: 600),
    this.restoreTimeout = const Duration(seconds: 4),
  }) : _transport = transport {
    _subscriptions.addAll([
      transport.on(WalkServiceMessages.state).listen(_onState),
      transport.on(WalkServiceMessages.event).listen(_onEvent),
      transport.on(WalkServiceMessages.ack).listen(_onAck),
    ]);
  }

  final WalkServiceTransport _transport;
  final Future<bool> Function()? _isServiceRunning;

  /// Arranca el servicio en segundo plano (para activar el modo automático con
  /// el servicio apagado). Opcional.
  final Future<void> Function()? _startService;

  /// Tiempo máximo esperando la respuesta del servicio a una orden.
  final Duration commandTimeout;

  /// Cada cuánto se repite la orden de iniciar mientras el servicio no
  /// responda (puede tardar en arrancar y no oírla la primera vez).
  final Duration retryInterval;

  /// Tiempo máximo esperando que el servicio diga si hay una actividad en
  /// curso (al abrir la app). Si no responde se asume que no la hay.
  final Duration restoreTimeout;

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final Map<String, Completer<WalkAck>> _pending = {};
  final StreamController<Duration> _elapsedController =
      StreamController<Duration>.broadcast();
  final StreamController<WalkSessionEvent> _eventsController =
      StreamController<WalkSessionEvent>.broadcast();

  WalkSessionSnapshot _snapshot = const WalkSessionSnapshot();
  bool _automaticEnabled = false;

  // ── Datos: los de la última foto del servicio ─────────────────────────

  /// Solo emite con la actividad en marcha (igual que el rastreador local):
  /// el bloc se apoya en eso para no pisar el estado "en pausa".
  @override
  Stream<Duration>? get elapsedStream => _elapsedController.stream;

  @override
  Duration? get elapsed => _snapshot.elapsed;

  @override
  double? get distance => _snapshot.distanceMeters;

  @override
  double? get caloriesBurned => _snapshot.caloriesBurned;

  @override
  int? get steps => _snapshot.steps;

  @override
  Coordinates? get startLocation => _snapshot.startLocation;

  @override
  Coordinates? get currentLocation => _snapshot.currentLocation;

  @override
  Stream<WalkSessionEvent> get sessionEvents => _eventsController.stream;

  @override
  WalkPauseReason get pauseReason => _snapshot.pauseReason;

  @override
  bool get isSessionActive => _snapshot.isActive;

  @override
  bool get automaticRecordingEnabled => _automaticEnabled;

  // ── Órdenes ───────────────────────────────────────────────────────────

  @override
  Future<void> start() async {
    // El servicio acaba de arrancar y puede no estar escuchando todavía:
    // se repite la orden hasta que responda (él ignora los duplicados).
    final ack = await _request(WalkServiceMessages.start, retryUntilAck: true);
    if (!ack.ok) {
      throw StateError(ack.error ?? 'No se pudo iniciar la actividad');
    }
  }

  @override
  void pause() {
    // Cambio inmediato en pantalla; el servicio confirma con la siguiente foto.
    _snapshot = _snapshot.copyWith(
      phase: WalkSessionPhase.paused,
      pauseReason: WalkPauseReason.user,
    );
    _transport.invoke(WalkServiceMessages.pause);
  }

  @override
  void resume() {
    _snapshot = _snapshot.copyWith(
      phase: WalkSessionPhase.tracking,
      pauseReason: WalkPauseReason.none,
    );
    _transport.invoke(WalkServiceMessages.resume);
  }

  @override
  Future<void> save() async {
    final ack = await _request(WalkServiceMessages.save);
    _snapshot = const WalkSessionSnapshot();
    if (ack.ok) return;
    if (ack.isValidation) {
      throw ExerciseValidationException(
        ack.error ?? 'No se pudo guardar la actividad',
      );
    }
    throw StateError(ack.error ?? 'No se pudo guardar la actividad');
  }

  @override
  Future<void> discard() async {
    _snapshot = const WalkSessionSnapshot();
    await _request(WalkServiceMessages.discard);
  }

  @override
  void reset() {
    _snapshot = const WalkSessionSnapshot();
  }

  /// El motor está en el servicio y la interfaz nunca lo detiene sin guardar
  /// o descartar; se resuelve como guardar.
  @override
  void stopAndSave() => unawaited(save().catchError((Object _) {}));

  /// Activa o desactiva el modo automático en el servicio. Para activarlo el
  /// servicio debe estar en marcha: es quien escucha el movimiento con la app
  /// cerrada. Devuelve false si el servicio no respondió.
  @override
  Future<bool> setAutomaticRecording(bool enabled) async {
    if (enabled) {
      await _startService?.call();
    } else {
      // Con el servicio apagado no hay nada que desactivar.
      final isRunning = _isServiceRunning;
      if (isRunning != null && !await isRunning()) {
        _automaticEnabled = false;
        return true;
      }
    }

    try {
      final ack = await _request(
        WalkServiceMessages.autoSet,
        // Tras arrancar, el servicio puede tardar en escuchar: se reintenta
        // hasta que responda (él ignora los duplicados).
        retryUntilAck: true,
        arguments: {'enabled': enabled},
      );
      if (ack.ok) _automaticEnabled = enabled;
      return ack.ok;
    } on TimeoutException {
      return false;
    }
  }

  @override
  Future<WalkSessionSnapshot?> restore() async {
    final isRunning = _isServiceRunning;
    if (isRunning != null && !await isRunning()) return null;

    try {
      final ack = await _request(
        WalkServiceMessages.sync,
        timeout: restoreTimeout,
      );
      final snapshot = ack.snapshot;
      if (snapshot == null || !snapshot.isActive) return null;
      _snapshot = snapshot;
      return snapshot;
    } on TimeoutException {
      return null; // el servicio no respondió: se asume que no hay actividad
    }
  }

  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
    _elapsedController.close();
    _eventsController.close();
  }

  // ── Mensajes del servicio ─────────────────────────────────────────────

  void _onState(Map<String, dynamic>? map) {
    if (map == null) return;
    final snapshot = WalkSessionSnapshot.fromMap(map);
    _snapshot = snapshot;
    if (snapshot.phase == WalkSessionPhase.tracking) {
      _elapsedController.add(snapshot.elapsed);
    }
  }

  void _onEvent(Map<String, dynamic>? map) {
    final event = walkEventFromMap(map);
    if (event == null) return;
    _snapshot = switch (event) {
      WalkAutoStarted() => _snapshot.copyWith(
        phase: WalkSessionPhase.tracking,
        pauseReason: WalkPauseReason.none,
      ),
      WalkAutoPaused() => _snapshot.copyWith(
        phase: WalkSessionPhase.paused,
        pauseReason: WalkPauseReason.inactivity,
      ),
      WalkAutoResumed() => _snapshot.copyWith(
        phase: WalkSessionPhase.tracking,
        pauseReason: WalkPauseReason.none,
      ),
      WalkAutoStopped() => const WalkSessionSnapshot(),
    };
    _eventsController.add(event);
  }

  void _onAck(Map<String, dynamic>? map) {
    if (map == null) return;
    final ack = WalkAck.fromMap(map);
    final pending = _pending[ack.requestId];
    if (pending != null && !pending.isCompleted) pending.complete(ack);
  }

  // ── Interno ───────────────────────────────────────────────────────────

  Future<WalkAck> _request(
    String command, {
    bool retryUntilAck = false,
    Duration? timeout,
    Map<String, dynamic>? arguments,
  }) async {
    final id = const Uuid().v4();
    final completer = Completer<WalkAck>();
    _pending[id] = completer;

    void send() => _transport.invoke(command, {...?arguments, 'requestId': id});
    send();
    final retry = retryUntilAck
        ? Timer.periodic(retryInterval, (_) => send())
        : null;

    try {
      return await completer.future.timeout(timeout ?? commandTimeout);
    } finally {
      retry?.cancel();
      _pending.remove(id);
    }
  }
}
