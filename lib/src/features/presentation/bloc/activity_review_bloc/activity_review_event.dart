// RESUMEN DE ACTIVIDAD · eventos (archivo nuevo).

abstract class ActivityReviewEvent {
  const ActivityReviewEvent();
}

/// La pantalla se abrió: trae la ruta y el desnivel de la actividad en curso.
class LoadActivityReviewEvent extends ActivityReviewEvent {
  const LoadActivityReviewEvent();
}

/// La persona tocó "Guardar actividad" (el guardado lo hace
/// ExerciseTrackingBloc).
class ActivityReviewSavingEvent extends ActivityReviewEvent {
  const ActivityReviewSavingEvent();
}

/// La actividad quedó guardada: prepara los datos de la imagen para compartir.
class ActivityReviewSavedEvent extends ActivityReviewEvent {
  const ActivityReviewSavedEvent();
}
