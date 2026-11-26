// UC-202 · REGLAS DE LA SESIÓN DE CAMINATA (archivo nuevo)
//
// Decide, solo con tiempos, qué debe pasar con una caminata en curso:
//
//   • En marcha y sin movimiento durante [WalkSessionRules.pauseAfterInactivity]
//     → se pausa por inactividad.
//   • Pausada por inactividad: si vuelve el movimiento → se reanuda; si pasa
//     [WalkSessionRules.stopAfterInactivity] desde el último movimiento → se
//     detiene y se guarda.
//   • Si cambia el día (00:00) → se detiene y se guarda, para que ningún
//     registro cruce dos fechas. Aplica también a una pausa del usuario.
//   • Una pausa hecha por la persona es firme: ni se reanuda ni se detiene
//     por inactividad, solo la cierra la persona o el cambio de día.
//
// Las mismas reglas valen para la caminata iniciada a mano y (Fase 2) para la
// automática. Dart puro y sin reloj propio: quien la use le pasa la hora, así
// se prueba sin esperar minutos reales.

import 'package:salud_ulv_app/src/core/models/walk_session.dart';

enum WalkPolicyAction {
  none,
  pauseForInactivity,
  resume,
  stopForInactivity,
  stopAtMidnight,
}

/// Tiempos de las reglas. Se concentran aquí para ajustarlos en un solo lugar.
class WalkSessionRules {
  const WalkSessionRules({
    this.pauseAfterInactivity = const Duration(minutes: 5),
    this.stopAfterInactivity = const Duration(minutes: 30),
  });

  /// Sin movimiento durante este tiempo, la actividad se pausa.
  final Duration pauseAfterInactivity;

  /// Sin movimiento durante este tiempo (contado desde el último movimiento,
  /// incluye el tiempo en pausa), la actividad se detiene y se guarda.
  final Duration stopAfterInactivity;
}

class WalkSessionPolicy {
  WalkSessionPolicy({this.rules = const WalkSessionRules()})
    : assert(rules.stopAfterInactivity > rules.pauseAfterInactivity);

  final WalkSessionRules rules;

  bool _active = false;
  WalkPauseReason _pauseReason = WalkPauseReason.none;
  DateTime? _startedAt;
  DateTime? _lastMovementAt;

  bool get isActive => _active;
  WalkPauseReason get pauseReason => _pauseReason;
  DateTime? get lastMovementAt => _lastMovementAt;

  /// Empieza a vigilar una actividad recién iniciada.
  void begin(DateTime now) {
    _active = true;
    _pauseReason = WalkPauseReason.none;
    _startedAt = now;
    _lastMovementAt = now;
  }

  void end() {
    _active = false;
    _pauseReason = WalkPauseReason.none;
    _startedAt = null;
    _lastMovementAt = null;
  }

  /// Hubo movimiento real (pasos o desplazamiento). Solo cuenta con la
  /// actividad en marcha: en pausa lo que reanuda es [evaluate].
  void markMovement(DateTime now) {
    if (_active && _pauseReason == WalkPauseReason.none) {
      _lastMovementAt = now;
    }
  }

  void pausedByUser() {
    if (_active) _pauseReason = WalkPauseReason.user;
  }

  void pausedForInactivity() {
    if (_active) _pauseReason = WalkPauseReason.inactivity;
  }

  /// La actividad vuelve a estar en marcha (la reanudó la persona o la
  /// supervisión). Se reinicia el conteo de inactividad.
  void resumed(DateTime now) {
    if (!_active) return;
    _pauseReason = WalkPauseReason.none;
    _lastMovementAt = now;
  }

  /// [movementWhilePaused]: el podómetro detectó pasos seguidos mientras la
  /// actividad estaba pausada por inactividad.
  WalkPolicyAction evaluate(DateTime now, {bool movementWhilePaused = false}) {
    if (!_active) return WalkPolicyAction.none;

    final startedAt = _startedAt!;
    if (!_isSameDay(startedAt, now)) return WalkPolicyAction.stopAtMidnight;

    final idle = now.difference(_lastMovementAt ?? startedAt);
    switch (_pauseReason) {
      case WalkPauseReason.none:
        return idle >= rules.pauseAfterInactivity
            ? WalkPolicyAction.pauseForInactivity
            : WalkPolicyAction.none;
      case WalkPauseReason.inactivity:
        // La detención manda sobre reanudar: pasada la inactividad larga la
        // caminata ya terminó y lo siguiente es otra distinta.
        if (idle >= rules.stopAfterInactivity) {
          return WalkPolicyAction.stopForInactivity;
        }
        return movementWhilePaused
            ? WalkPolicyAction.resume
            : WalkPolicyAction.none;
      case WalkPauseReason.user:
        return WalkPolicyAction.none;
    }
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
