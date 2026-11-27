import 'dart:async';
import 'package:rxdart/rxdart.dart';

// DateTime? lastStepTime;

// double smoothMagnitude = 0.0;
// double magnitudeBaseline = 0.0;

// bool countStep({
//   required List<double> accelerometerData,
// }) {
//   const double smoothAlpha = 0.8;
//   const double baselineAlpha = 0.95;
//   const double dynamicThreshold = 1.0;

//   const int minStepIntervalMs = 350;
//   const int maxStepIntervalMs = 1000;

//   final x = accelerometerData[0];
//   final y = accelerometerData[1];
//   final z = accelerometerData[2];

//   // Magnitud del movimiento.
//   final magnitude = sqrt(
//     x * x +
//     y * y +
//     z * z,
//   );

//   // Suavizado.
//   smoothMagnitude =
//       smoothAlpha * smoothMagnitude +
//       (1 - smoothAlpha) * magnitude;

//   // Nivel normal del dispositivo.
//   magnitudeBaseline =
//       baselineAlpha * magnitudeBaseline +
//       (1 - baselineAlpha) * smoothMagnitude;

//   // Movimiento relativo al nivel normal.
//   final movementSignal =
//       smoothMagnitude - magnitudeBaseline;

//   final now = DateTime.now();

//   bool validInterval = true;

//   if (lastStepTime != null) {
//     final elapsedMs =
//         now.difference(lastStepTime!).inMilliseconds;

//     validInterval =
//         elapsedMs >= minStepIntervalMs &&
//         elapsedMs <= maxStepIntervalMs;
//   }

//   final isPeak =
//       movementSignal > dynamicThreshold;

//   final stepDetected =
//       isPeak && validInterval;

//   debugPrint(
//     'ACCEL '
//     'mag=${magnitude.toStringAsFixed(3)} '
//     'smooth=${smoothMagnitude.toStringAsFixed(3)} '
//     'baseline=${magnitudeBaseline.toStringAsFixed(3)} '
//     'signal=${movementSignal.toStringAsFixed(3)} '
//     'threshold=$dynamicThreshold '
//     'intervalValid=$validInterval '
//     'step=$stepDetected',
//   );

//   if (stepDetected) {
//     lastStepTime = now;
//     return true;
//   }

//   return false;
// }

// double smoothMagnitude = 0.0;
// double baseline = 0.0;

// DateTime lastStepTime =
//     DateTime.fromMillisecondsSinceEpoch(0);

// bool countStep({
//   required List<double> accelerometerData,
// }) {
//   const smoothAlpha = 0.8;
//   const baselineAlpha = 0.95;
//   const threshold = 0.8;
//   bool step = false;

//   final x = accelerometerData[0];
//   final y = accelerometerData[1];
//   final z = accelerometerData[2];

//   final magnitude = sqrt(
//     x * x +
//     y * y +
//     z * z,
//   );

//   // Suavizar señal
//   smoothMagnitude =
//       smoothAlpha * smoothMagnitude +
//       (1 - smoothAlpha) * magnitude;

//   // Aprender el nivel normal del teléfono
//   baseline =
//       baselineAlpha * baseline +
//       (1 - baselineAlpha) * smoothMagnitude;

//   // Cuánto sobresale la señal respecto al baseline
//   final signal = smoothMagnitude - baseline;

//   final now = DateTime.now();

//   final enoughTime =
//       now.difference(lastStepTime) >
//       const Duration(milliseconds: 300);

//   debugPrint(
//   'ACCEL '
//   'x=${x.toStringAsFixed(3)} '
//   'y=${y.toStringAsFixed(3)} '
//   'z=${z.toStringAsFixed(3)} '
//   'magnitude=${magnitude.toStringAsFixed(3)} '
//   'smooth=${smoothMagnitude.toStringAsFixed(3)} '
//   'threshold=$enoughTime '
//   'step=$step',
// );

//   if (signal > threshold && enoughTime) {
//     lastStepTime = now;
//     step = true;
//     return step;
//   }

//   return step;
// }

// Calculate calories
// CAMBIO (calorías): faltaba multiplicar por 3.5 (kcal por minuto =
// MET × 3.5 × kg / 200); salían 3.5 veces menores. Reemplaza también a
// calculateCaloriesBurned, que repetía la misma fórmula.
double calculateCalories({
  required Duration elapsed,
  required double weightKg,
  required double met,
}) {
  final minutes = elapsed.inMilliseconds / 60000;
  return minutes * met * 3.5 * weightKg / 200;
}

// CAMBIO (calorías por velocidad): caminata y running usan las ecuaciones del
// ACSM en terreno plano, VO2 (ml/kg/min) = k × metros por minuto + 3.5. Sumadas
// en el tiempo solo dependen de la distancia y la duración.
const double walkingOxygenPerMeterMinute = 0.1;
const double runningOxygenPerMeterMinute = 0.2;

double calculateCaloriesBySpeed({
  required double distanceMeters,
  required Duration elapsed,
  required double weightKg,
  required double k,
}) {
  final minutes = elapsed.inMilliseconds / 60000;
  final meters = distanceMeters.isFinite && distanceMeters > 0
      ? distanceMeters
      : 0.0;
  return (k * meters + 3.5 * minutes) * weightKg / 200;
}

// CAMBIO (calorías por velocidad): MET de ciclismo (Compendium of Physical
// Activities 2024). Menos de 3 km/h se toma como estar detenido.
double cyclingMet(double speedKmh) {
  if (!speedKmh.isFinite || speedKmh < 3) return 1.3;
  return switch (speedKmh) {
    < 16.1 => 4.0,
    < 19.3 => 6.8,
    < 22.5 => 8.0,
    < 25.7 => 10.0,
    < 32.2 => 12.0,
    _ => 16.8,
  };
}

/// Calorías de ciclismo sumadas tramo por tramo: cada tramo usa el MET de su
/// propia velocidad, así el total nunca baja al cambiar de velocidad.
class CyclingCalories {
  double _total = 0;
  Duration _counted = Duration.zero;

  double get total => _total;

  void add({
    required Duration elapsed,
    required double speedKmh,
    required double weightKg,
  }) {
    final segment = elapsed - _counted;
    if (segment <= Duration.zero) return;
    _total += calculateCalories(
      elapsed: segment,
      weightKg: weightKg,
      met: cyclingMet(speedKmh),
    );
    _counted = elapsed;
  }

  void reset() {
    _total = 0;
    _counted = Duration.zero;
  }
}

// CAMBIO (peso): las calorías usan el peso del último registro antropométrico;
// 70 kg solo si no hay uno válido.
const double defaultWeightKg = 70;

double weightForCalories(double? weightKg) =>
    weightKg != null && weightKg.isFinite && weightKg > 0
    ? weightKg
    : defaultWeightKg;

double calculateSpeed() {
  return 0.0;
}

// Average calculator
double avgCalculator(List<num> values) {
  if (values.isEmpty) return 0;

  num sum = 0;

  for (num x in values) {
    sum += x;
  }

  return (sum / values.length);
}

double maxValue(Iterable<double> values, {double fallback = 0}) {
  double? max;
  for (final v in values) {
    if (!v.isFinite) continue;
    if (max == null || v > max) max = v;
  }
  return max ?? fallback;
}

double calculateStepsPerMinute(int steps, Duration time) {
  final double minutes = time.inSeconds / 60.0;

  if (minutes <= 0) return 0.0;

  final double stepsPerMinute = steps / minutes;

  return stepsPerMinute;
}

// UC-202: cadencia promedio (pasos/min) para pantalla y notificación. La usan la
// app y el servicio en segundo plano, por eso vive aquí. Null si la actividad
// no cuenta pasos (ciclismo) o aún es muy pronto: con pocos segundos la cifra
// es ruido.
double? averageCadence({
  required int? steps,
  required Duration elapsed,
  int minimumSeconds = 10,
}) {
  if (steps == null || elapsed.inSeconds < minimumSeconds) return null;
  return calculateStepsPerMinute(steps, elapsed);
}

// CAMBIO (avgSteps): se quitó valueByTime, que daba el doble de los pasos por
// minuto. avgSteps ahora usa calculateStepsPerMinute.

double totalElevationGain(List<num> elevationDeltas) {
  if (elevationDeltas.isEmpty) return 0.0;

  return elevationDeltas
      .where((delta) => delta > 0)
      .fold<num>(0, (sum, d) => sum + d)
      .toDouble();
}

// Calculate cadence
double calculateCadence(int movementDelta, Duration duration) {
  if (duration.inSeconds <= 0 || movementDelta <= 0) {
    return 0;
  }

  return movementDelta / duration.inSeconds;
}

// CAMBIO (ritmo): el mínimo era 2 min/km y dejaba en 0 el ciclismo a más de
// 30 km/h; ahora admite hasta 80 km/h (0.75 min/km). También es el ritmo
// promedio de la actividad: tiempo total / distancia total.
double calculatePace(Duration duration, double distanceMeters) {
  if (duration.inMilliseconds <= 0 || distanceMeters <= 0) return 0;

  final minutes = duration.inMilliseconds / 60000;
  final km = distanceMeters / 1000;
  final pace = minutes / km;

  if (pace > 30 || pace < 0.75) return 0;

  return pace;
}

// Reductor of stream speed
Stream<T> streamSpeedReductor<T>(Stream<T> stream, int pMilliseconds) {
  return stream.throttleTime(Duration(milliseconds: pMilliseconds));
}

// General timer for exercises
// CAMBIO (cronómetro): el tiempo sale del reloj (suma de los tramos sin pausa) y
// no de contar avisos del temporizador, que se atrasan si el sistema suspende la
// app. El temporizador solo refresca la pantalla.
class ExerciseTimer {
  ExerciseTimer({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  Duration _accumulated = Duration.zero;
  DateTime? _runningSince;
  Timer? _timer;

  final _controller = StreamController<Duration>.broadcast();
  Stream<Duration> get stream => _controller.stream;

  /// En segundos completos, con 50 ms de margen para que un aviso que llegue una
  /// pizca antes no se quede en el segundo anterior.
  Duration get elapsed =>
      Duration(seconds: (_exact.inMilliseconds + 50) ~/ 1000);
  bool get isPaused => _runningSince == null;

  Duration get _exact {
    final since = _runningSince;
    if (since == null) return _accumulated;
    final running = _clock().difference(since);
    // Un ajuste del reloj hacia atrás no resta tiempo.
    return running.isNegative ? _accumulated : _accumulated + running;
  }

  void start() {
    _accumulated = Duration.zero;
    _runningSince = _clock();
    _run();
  }

  void pause() {
    _timer?.cancel();
    if (_runningSince == null) return;
    _accumulated = _exact;
    _runningSince = null;
  }

  void resume() {
    if (_runningSince != null) return;
    _runningSince = _clock();
    _run();
  }

  void stop() => pause();

  void reset() {
    _timer?.cancel();
    _accumulated = Duration.zero;
    _runningSince = null;
  }

  void dispose() {
    _timer?.cancel();
    _controller.close();
  }

  void _run() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _controller.add(elapsed);
    });
  }
}
