// RACHA DE ACTIVIDAD (archivo nuevo, UC-209)
//
// Resumen que se calcula con las actividades guardadas en el teléfono. No se
// guarda en ninguna tabla ni se envía al servidor.

/// Cómo se muestra un día de la semana actual.
enum StreakDayStatus {
  /// Tiene al menos una actividad guardada.
  active,

  /// Ya pasó sin actividad (después de la primera actividad de la persona).
  missed,

  /// Anterior a la primera actividad: no cuenta como fallado.
  none,

  /// Hoy, todavía sin actividad.
  pending,

  /// Aún no llega.
  future,
}

class StreakDay {
  const StreakDay({
    required this.date,
    required this.status,
    this.isToday = false,
  });

  final DateTime date;
  final StreakDayStatus status;
  final bool isToday;
}

class StreakSummary {
  const StreakSummary({
    required this.current,
    required this.best,
    required this.hasHistory,
    required this.activeToday,
    required this.week,
    required this.weekDistanceMeters,
    required this.weekDuration,
    required this.weekCalories,
  });

  /// Días seguidos con actividad. Si hoy aún no hay, cuenta hasta ayer.
  final int current;

  /// La racha más larga de las actividades guardadas.
  final int best;

  /// Hay al menos una actividad guardada.
  final bool hasHistory;

  final bool activeToday;

  /// De lunes a domingo de la semana actual.
  final List<StreakDay> week;

  final double weekDistanceMeters;
  final Duration weekDuration;
  final double weekCalories;

  int get weekActiveDays =>
      week.where((day) => day.status == StreakDayStatus.active).length;
}
