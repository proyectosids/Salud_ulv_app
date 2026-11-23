// UC-203 · TEXTO DE LA NOTIFICACIÓN DE ACTIVIDAD (archivo nuevo)
//
// Datos de la actividad en curso que se muestran en la notificación del
// servicio en segundo plano, para consultarlos sin abrir la app.
//
// Dart puro (sin Flutter ni plugins) por dos motivos: el servicio corre en un
// isolate distinto al de la app, así que los datos viajan como un Map de
// valores simples ([toMap] / [fromMap]); y así el formateo se puede probar.
//
// La notificación del servicio (plugin flutter_background_service) solo
// admite título y UNA línea de texto, sin estilo expandible; por eso lo
// esencial va en el título y el resto, elegido según la actividad, en el texto:
//
//   Título (siempre): "<Actividad> · <distancia> · <tiempo>"
//   Texto  Caminata:  "4210 pasos · 7:22 /km · 210 kcal · 112 pasos/min"
//   Texto  Running:   "Prom 5:25 /km · Actual 5:10 /km · 310 kcal · 168 pasos/min"
//   Texto  Ciclismo:  "18.4 km/h · Prom 16.9 km/h · 420 kcal"
//                      (en bici se usa velocidad, no min/km, y no hay cadencia)
//
// Los datos van ordenados por importancia: si Android recorta la línea por
// falta de ancho, lo que se pierde es lo último (calorías / cadencia).
// Cuando la actividad está en pausa, el texto empieza con "En pausa".

/// Tipo de actividad que se está registrando.
enum NotificationActivity { walk, running, cycling }

extension NotificationActivityX on NotificationActivity {
  String get label => switch (this) {
    NotificationActivity.walk => 'Caminata',
    NotificationActivity.running => 'Running',
    NotificationActivity.cycling => 'Ciclismo',
  };
}

class ExerciseNotificationData {
  const ExerciseNotificationData({
    required this.activity,
    required this.distanceMeters,
    required this.elapsedSeconds,
    this.steps,
    this.currentSpeedMetersPerSecond,
    this.caloriesBurned,
    this.cadence,
  });

  final NotificationActivity activity;
  final double distanceMeters;
  final int elapsedSeconds;

  /// `null` si el rastreador de la actividad no cuenta pasos.
  final int? steps;

  /// Velocidad del momento (GPS) en m/s; `null` si no se conoce.
  final double? currentSpeedMetersPerSecond;

  /// Calorías quemadas (kcal); `null` si no se conocen.
  final double? caloriesBurned;

  /// Cadencia promedio en pasos/min; `null` si la actividad no cuenta pasos
  /// o aún es pronto para que sea confiable.
  final double? cadence;

  /// Distancia mínima para calcular un promedio con sentido: con pocos metros
  /// recorridos el cociente tiempo/distancia se dispara.
  static const _minDistanceForAverageMeters = 50.0;

  /// Por debajo de esta velocidad (m/s) se considera que la persona está
  /// detenida y no se calcula un ritmo del momento (daría valores enormes).
  static const _minMovingSpeed = 0.5;

  Map<String, dynamic> toMap() => {
    'activity': activity.name,
    'distanceMeters': distanceMeters,
    'elapsedSeconds': elapsedSeconds,
    'steps': steps,
    'currentSpeed': currentSpeedMetersPerSecond,
    'caloriesBurned': caloriesBurned,
    'cadence': cadence,
  };

  factory ExerciseNotificationData.fromMap(Map<dynamic, dynamic> map) {
    return ExerciseNotificationData(
      activity: NotificationActivity.values.firstWhere(
        (value) => value.name == map['activity'],
        orElse: () => NotificationActivity.walk,
      ),
      distanceMeters: (map['distanceMeters'] as num?)?.toDouble() ?? 0,
      elapsedSeconds: (map['elapsedSeconds'] as num?)?.toInt() ?? 0,
      steps: (map['steps'] as num?)?.toInt(),
      currentSpeedMetersPerSecond: (map['currentSpeed'] as num?)?.toDouble(),
      caloriesBurned: (map['caloriesBurned'] as num?)?.toDouble(),
      cadence: (map['cadence'] as num?)?.toDouble(),
    );
  }

  // ── Textos de cada dato ───────────────────────────────────────────────

  String get distanceLabel =>
      '${(distanceMeters / 1000).toStringAsFixed(2)} km';

  /// "25:02" o "1:05:10" si pasa de una hora.
  String get timeLabel {
    final hours = elapsedSeconds ~/ 3600;
    final minutes = (elapsedSeconds % 3600) ~/ 60;
    final seconds = elapsedSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
  }

  /// Ritmo promedio "7:30 /km" (tiempo total / distancia total); "--" si
  /// todavía no se ha recorrido lo suficiente.
  String get averagePaceLabel {
    if (distanceMeters < _minDistanceForAverageMeters || elapsedSeconds <= 0) {
      return '--';
    }
    return _formatPace((elapsedSeconds / 60) / (distanceMeters / 1000));
  }

  /// Ritmo del momento a partir de la velocidad GPS; "--" si está detenido.
  String get currentPaceLabel {
    final speed = currentSpeedMetersPerSecond;
    if (speed == null || !speed.isFinite || speed < _minMovingSpeed) {
      return '--';
    }
    return _formatPace((1000 / speed) / 60);
  }

  /// Velocidad promedio "16.9 km/h"; "--" si todavía no hay distancia útil.
  String get averageSpeedLabel {
    if (distanceMeters < _minDistanceForAverageMeters || elapsedSeconds <= 0) {
      return '--';
    }
    return _formatSpeed(distanceMeters / elapsedSeconds);
  }

  /// Velocidad del momento "18.4 km/h"; "--" si no se conoce.
  String get currentSpeedLabel {
    final speed = currentSpeedMetersPerSecond;
    if (speed == null || !speed.isFinite) return '--';
    return _formatSpeed(speed);
  }

  /// "210 kcal"; `null` (se omite) si no se conocen las calorías.
  String? get caloriesLabel {
    final calories = caloriesBurned;
    if (calories == null || !calories.isFinite || calories < 0) return null;
    return '${calories.round()} kcal';
  }

  /// "112 pasos/min"; `null` (se omite) si no hay cadencia confiable.
  String? get cadenceLabel {
    final value = cadence;
    if (value == null || !value.isFinite || value <= 0) return null;
    return '${value.round()} pasos/min';
  }

  // ── Notificación ──────────────────────────────────────────────────────

  String get title => '${activity.label} · $distanceLabel · $timeLabel';

  /// [isTracking] false = actividad en pausa.
  String content({required bool isTracking}) {
    final parts = [
      if (!isTracking) 'En pausa',
      ...switch (activity) {
        NotificationActivity.walk => [
          if (steps != null) '$steps pasos',
          averagePaceLabel,
          ?caloriesLabel,
          ?cadenceLabel,
        ],
        NotificationActivity.running => [
          'Prom $averagePaceLabel',
          'Actual $currentPaceLabel',
          ?caloriesLabel,
          ?cadenceLabel,
        ],
        NotificationActivity.cycling => [
          currentSpeedLabel,
          'Prom $averageSpeedLabel',
          ?caloriesLabel,
        ],
      },
    ];
    return parts.join(' · ');
  }

  // ── Formato ───────────────────────────────────────────────────────────

  static String _formatPace(double minutesPerKm) {
    var minutes = minutesPerKm.floor();
    var seconds = ((minutesPerKm - minutes) * 60).round();
    if (seconds == 60) {
      minutes += 1;
      seconds = 0;
    }
    return '$minutes:${seconds.toString().padLeft(2, '0')} /km';
  }

  static String _formatSpeed(double metersPerSecond) =>
      '${(metersPerSecond * 3.6).toStringAsFixed(1)} km/h';
}
