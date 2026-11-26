// UC-202 · PROTOCOLO ENTRE LA APP Y EL SERVICIO DE LA CAMINATA (archivo nuevo)
//
// En Android el motor de la caminata corre dentro del servicio en segundo plano
// (otro isolate) para que siga funcionando con la app cerrada. La app (UI) lo
// controla a distancia con estos mensajes; el canal del plugin solo admite
// JSON, por eso todo viaja como Map de valores simples.
//
//   App → servicio (órdenes, con requestId para confirmar y reintentar):
//     walk.start · walk.pause · walk.resume · walk.save · walk.discard · walk.sync
//     walk.auto.set  activa / desactiva el modo automático ({enabled: bool})
//   Servicio → app:
//     walk.state  foto del estado (cada segundo mientras hay actividad)
//     walk.ack    respuesta a una orden (con requestId)
//     walk.event  inicio / pausa / reanudación / detención automáticos
//
// Dart puro: la app y el servicio usan el mismo archivo y se prueba sin plugin.

import 'package:salud_ulv_app/src/core/models/walk_session.dart';

/// Canal de mensajes. En producción lo respaldan FlutterBackgroundService (lado
/// app) y ServiceInstance (lado servicio); ambos tienen estas dos operaciones.
class WalkServiceTransport {
  const WalkServiceTransport({required this.on, required this.invoke});

  final Stream<Map<String, dynamic>?> Function(String method) on;
  final void Function(String method, [Map<String, dynamic>? args]) invoke;
}

abstract final class WalkServiceMessages {
  static const start = 'walk.start';
  static const pause = 'walk.pause';
  static const resume = 'walk.resume';
  static const save = 'walk.save';
  static const discard = 'walk.discard';
  static const sync = 'walk.sync';

  /// UC-202 · Fase 2: activar o desactivar el modo automático en el servicio.
  static const autoSet = 'walk.auto.set';

  static const state = 'walk.state';
  static const ack = 'walk.ack';
  static const event = 'walk.event';
}

/// Respuesta del servicio a una orden de la app.
class WalkAck {
  const WalkAck({
    required this.requestId,
    required this.ok,
    this.error,
    this.isValidation = false,
    this.snapshot,
  });

  final String requestId;
  final bool ok;
  final String? error;

  /// El motor rechazó la actividad por no cumplir los mínimos (muy corta):
  /// la app lo muestra como aviso de validación, no como fallo.
  final bool isValidation;

  /// Estado de la actividad; solo en la respuesta a walk.sync.
  final WalkSessionSnapshot? snapshot;

  Map<String, dynamic> toMap() => {
    'requestId': requestId,
    'ok': ok,
    'error': error,
    'isValidation': isValidation,
    if (snapshot != null) 'snapshot': snapshot!.toMap(),
  };

  factory WalkAck.fromMap(Map<dynamic, dynamic> map) {
    final rawSnapshot = map['snapshot'];
    return WalkAck(
      requestId: map['requestId'] as String? ?? '',
      ok: map['ok'] == true,
      error: map['error'] as String?,
      isValidation: map['isValidation'] == true,
      snapshot: rawSnapshot is Map
          ? WalkSessionSnapshot.fromMap(rawSnapshot)
          : null,
    );
  }
}

Map<String, dynamic> walkEventToMap(WalkSessionEvent event) {
  return switch (event) {
    WalkAutoStarted() => {'type': 'started'},
    WalkAutoPaused() => {'type': 'paused'},
    WalkAutoResumed() => {'type': 'resumed'},
    WalkAutoStopped() => {
      'type': 'stopped',
      'reason': event.reason.name,
      'saved': event.saved,
      'message': event.message,
      'distanceMeters': event.distanceMeters?.isFinite == true
          ? event.distanceMeters
          : null,
      'elapsedSeconds': event.elapsed?.inSeconds,
    },
  };
}

/// null si el mensaje no corresponde a ningún aviso conocido.
WalkSessionEvent? walkEventFromMap(Map<dynamic, dynamic>? map) {
  switch (map?['type']) {
    case 'started':
      return const WalkAutoStarted();
    case 'paused':
      return const WalkAutoPaused();
    case 'resumed':
      return const WalkAutoResumed();
    case 'stopped':
      final elapsedSeconds = (map!['elapsedSeconds'] as num?)?.toInt();
      return WalkAutoStopped(
        reason: WalkStopReason.values.firstWhere(
          (value) => value.name == map['reason'],
          orElse: () => WalkStopReason.inactivity,
        ),
        saved: map['saved'] == true,
        message: map['message'] as String?,
        distanceMeters: (map['distanceMeters'] as num?)?.toDouble(),
        elapsed: elapsedSeconds == null
            ? null
            : Duration(seconds: elapsedSeconds),
      );
    default:
      return null;
  }
}
