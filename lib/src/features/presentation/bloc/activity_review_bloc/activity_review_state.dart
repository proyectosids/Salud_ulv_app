// RESUMEN DE ACTIVIDAD · estado (archivo nuevo).

import 'package:salud_ulv_app/src/core/models/activity_summary.dart';

class ActivityReviewState {
  const ActivityReviewState({
    required this.summary,
    this.loadingRoute = true,
    this.saving = false,
    this.savedSummary,
  });

  /// Lo que muestra la pantalla: los datos al tocar ✓, más la ruta y el
  /// desnivel cuando terminan de leerse.
  final ActivitySummary summary;

  final bool loadingRoute;

  /// Se está guardando: los botones no responden.
  final bool saving;

  /// Datos de la actividad ya guardada; al tenerlos se abre la imagen para
  /// compartir.
  final ActivitySummary? savedSummary;

  ActivityReviewState copyWith({
    ActivitySummary? summary,
    bool? loadingRoute,
    bool? saving,
    ActivitySummary? savedSummary,
  }) {
    return ActivityReviewState(
      summary: summary ?? this.summary,
      loadingRoute: loadingRoute ?? this.loadingRoute,
      saving: saving ?? this.saving,
      savedSummary: savedSummary ?? this.savedSummary,
    );
  }
}
