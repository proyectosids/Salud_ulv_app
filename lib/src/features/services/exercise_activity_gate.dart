// UC-202 · COMPUERTA DE ACTIVIDAD EN CURSO (archivo nuevo)
//
// Dice si la persona tiene una actividad en curso en la pantalla (de cualquier
// tipo: caminata, running o ciclismo). El modo automático de iOS lo consulta
// antes de iniciar una caminata por su cuenta, para no abrir una encima de otra
// actividad. ExerciseTrackingBloc lo mantiene al día; el modo automático solo lo
// lee.
//
// (En Android el servicio deduce lo mismo de los mensajes startTracking /
// stopTracking que ya recibe de la app, así que no usa esta compuerta.)

class ExerciseActivityGate {
  bool _busy = false;

  /// Hay una actividad en marcha o en pausa en la pantalla.
  bool get isBusy => _busy;

  void setBusy(bool busy) => _busy = busy;
}
