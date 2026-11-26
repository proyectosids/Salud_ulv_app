// UC-202 · DETECTOR DE CAMINATA PARA EL MODO AUTOMÁTICO (archivo nuevo)
//
// Decide cuándo la persona "está caminando de verdad" a partir del total de
// pasos que reporta el podómetro del sistema, para iniciar una actividad sin
// que nadie la inicie.
//
// Regla: [requiredSteps] pasos dentro de una ventana de [window]. Con esto un
// paso suelto (se levanta el teléfono, un movimiento en la silla) nunca inicia
// nada, y caminar de verdad (~2 pasos por segundo) lo dispara en unos 10 s.
// No usa el GPS a propósito: tenerlo encendido todo el día gastaría la batería.
//
// Tras detener una actividad a mano puede pedirse [reset] con `requireCalm`:
// la persona probablemente sigue caminando al terminar y no debe iniciarse otra
// al instante; el detector espera una pausa de [calmGap] sin pasos antes de
// volver a escuchar.
//
// Dart puro y con la hora inyectada: se prueba sin esperar tiempo real.

class AutoWalkDetector {
  AutoWalkDetector({
    this.requiredSteps = 20,
    this.window = const Duration(seconds: 30),
    this.calmGap = const Duration(minutes: 3),
  }) : assert(requiredSteps > 0);

  /// Pasos necesarios dentro de [window] para considerar que camina.
  final int requiredSteps;
  final Duration window;

  /// Pausa sin pasos que debe haber antes de volver a detectar, cuando se pide
  /// esperar calma en [reset].
  final Duration calmGap;

  final List<_Reading> _readings = [];
  int? _lastTotal;
  DateTime? _lastStepAt;
  bool _calmRequired = false;

  /// Empieza de cero (también al suscribirse otra vez al podómetro, cuyo total
  /// vuelve a empezar). Con [requireCalm] se exige antes una pausa sin pasos,
  /// contada desde [now].
  void reset({bool requireCalm = false, DateTime? now}) {
    _readings.clear();
    _lastTotal = null;
    _calmRequired = requireCalm;
    _lastStepAt = requireCalm ? (now ?? DateTime.now()) : null;
  }

  /// Registra el total de pasos del podómetro en el instante [now]. Devuelve
  /// true cuando se acaba de detectar una caminata (una sola vez: después hay
  /// que llamar a [reset]).
  bool observe(int totalSteps, DateTime now) {
    final previous = _lastTotal;
    _lastTotal = totalSteps;

    // Primera lectura: solo fija la referencia.
    if (previous == null) {
      _readings
        ..clear()
        ..add(_Reading(now, totalSteps));
      return false;
    }

    // El total bajó: el podómetro se reinició. Se toma como nueva referencia.
    if (totalSteps < previous) {
      _readings
        ..clear()
        ..add(_Reading(now, totalSteps));
      return false;
    }

    // Sin pasos nuevos no hay movimiento que evaluar.
    if (totalSteps == previous) return false;

    if (_calmRequired) {
      final lastStep = _lastStepAt;
      final calmElapsed =
          lastStep != null && now.difference(lastStep) >= calmGap;
      _lastStepAt = now;
      if (!calmElapsed) {
        _readings.clear();
        return false;
      }
      // La pausa ya ocurrió: este es el primer movimiento de una caminata nueva.
      _calmRequired = false;
      _readings
        ..clear()
        ..add(_Reading(now, previous));
    }
    _lastStepAt = now;

    _readings.add(_Reading(now, totalSteps));
    // Se descartan las lecturas que ya salieron de la ventana.
    while (_readings.length > 1 &&
        now.difference(_readings.first.at) > window) {
      _readings.removeAt(0);
    }

    final gained = totalSteps - _readings.first.total;
    if (gained < requiredSteps) return false;

    _readings.clear();
    return true;
  }
}

class _Reading {
  const _Reading(this.at, this.total);

  final DateTime at;
  final int total;
}
