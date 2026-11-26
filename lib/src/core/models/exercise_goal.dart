// UC-208 · METAS DE ACTIVIDADES (archivo nuevo)
//
// Modelo de la meta que cada persona se pone para cada tipo de ejercicio.
//
// Respecto al modelo propuesto en la especificación (Nombre, Ejercicio
// específico, Cantidad):
//  • Ejercicio específico → [categoryID] (mismos ids que ActivityCategory).
//  • Cantidad             → [target].
//  • Nombre               → no se guarda: se deriva del ejercicio ("Meta de
//    caminatas"), así nunca puede quedar desfasado del tipo de ejercicio.
//  • Se añade [userUUID] porque la base de datos es local y puede haber más de
//    una cuenta en el mismo dispositivo.
// La unidad tampoco se guarda: la determina el ejercicio (pasos para
// caminatas, kilómetros para running y ciclismo).

import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';

enum GoalUnit { steps, kilometers }

/// Meta guardada de una persona para un ejercicio.
class ExerciseGoal {
  final String? userUUID;
  final int categoryID;
  final double target;
  final DateTime? updatedAt;

  const ExerciseGoal({
    required this.categoryID,
    required this.target,
    this.userUUID,
    this.updatedAt,
  });

  GoalUnit get unit => ExerciseGoalRules.unitFor(categoryID);
}

/// Valores predeterminados, unidad y límites de cada meta.
abstract final class ExerciseGoalRules {
  /// Ejercicios que admiten meta, en el orden en que se muestran.
  static const List<int> categories = [
    ExerciseCategoryIds.walk,
    ExerciseCategoryIds.running,
    ExerciseCategoryIds.cycling,
  ];

  static bool isSupported(int categoryID) => categories.contains(categoryID);

  static GoalUnit unitFor(int categoryID) => switch (categoryID) {
    ExerciseCategoryIds.walk => GoalUnit.steps,
    _ => GoalUnit.kilometers,
  };

  /// Meta que se usa mientras la persona no establezca una propia.
  static double defaultTargetFor(int categoryID) => switch (categoryID) {
    ExerciseCategoryIds.walk => 4000, // pasos
    ExerciseCategoryIds.running => 3, // km
    ExerciseCategoryIds.cycling => 7, // km
    _ => throw ArgumentError.value(categoryID, 'categoryID', 'sin meta'),
  };

  // Límites para evitar metas sin sentido (0, negativas o absurdas) que dejarían
  // el anillo de progreso inservible.
  static double minTargetFor(int categoryID) => switch (unitFor(categoryID)) {
    GoalUnit.steps => 100,
    GoalUnit.kilometers => 0.5,
  };

  static double maxTargetFor(int categoryID) => switch (unitFor(categoryID)) {
    GoalUnit.steps => 100000,
    GoalUnit.kilometers => switch (categoryID) {
      ExerciseCategoryIds.cycling => 500,
      _ => 100,
    },
  };

  /// Texto del problema, o null si [target] es una meta válida.
  static String? validate(int categoryID, double? target) {
    if (!isSupported(categoryID)) return 'Este ejercicio no admite metas.';
    if (target == null || !target.isFinite) return 'Escribe un número válido.';

    final min = minTargetFor(categoryID);
    final max = maxTargetFor(categoryID);
    final unit = unitFor(categoryID);

    if (unit == GoalUnit.steps && target != target.roundToDouble()) {
      return 'Los pasos deben ser un número entero.';
    }
    if (target < min || target > max) {
      final unitLabel = unit == GoalUnit.steps ? 'pasos' : 'km';
      return 'La meta debe estar entre ${_plain(min)} y ${_plain(max)} '
          '$unitLabel.';
    }
    return null;
  }

  static String _plain(double value) =>
      value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
}

/// Las metas vigentes de una persona: las que ella estableció y, para el resto,
/// las predeterminadas. Siempre hay una meta para cada ejercicio, así que las
/// pantallas nunca tienen que resolver "no hay meta".
class ExerciseGoals {
  final Map<int, double> _targets;
  final Set<int> _custom;

  const ExerciseGoals._(this._targets, this._custom);

  /// Solo valores predeterminados (sin sesión, sin datos o ante un error).
  factory ExerciseGoals.defaults() {
    return ExerciseGoals._({
      for (final id in ExerciseGoalRules.categories)
        id: ExerciseGoalRules.defaultTargetFor(id),
    }, const {});
  }

  /// Los predeterminados con las metas guardadas encima. Ignora metas de
  /// ejercicios desconocidos o con un valor que ya no es válido.
  factory ExerciseGoals.fromSaved(Iterable<ExerciseGoal> saved) {
    final targets = ExerciseGoals.defaults()._targets;
    final custom = <int>{};
    for (final goal in saved) {
      if (ExerciseGoalRules.validate(goal.categoryID, goal.target) != null) {
        continue;
      }
      targets[goal.categoryID] = goal.target;
      custom.add(goal.categoryID);
    }
    return ExerciseGoals._(targets, custom);
  }

  /// Meta del ejercicio (la establecida o, si no, la predeterminada).
  double targetFor(int categoryID) =>
      _targets[categoryID] ?? ExerciseGoalRules.defaultTargetFor(categoryID);

  /// true si la persona la estableció; false si es la predeterminada.
  bool isCustom(int categoryID) => _custom.contains(categoryID);

  GoalUnit unitFor(int categoryID) => ExerciseGoalRules.unitFor(categoryID);

  ExerciseGoals withTarget(int categoryID, double target) {
    return ExerciseGoals._(
      {..._targets, categoryID: target},
      {..._custom, categoryID},
    );
  }
}
