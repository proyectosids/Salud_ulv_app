// UC-202 · MODO DE REGISTRO DE LAS CAMINATAS (archivo nuevo)
//
// La persona elige en Perfil > Ejercicios cómo se registran sus caminatas:
//  • manual: ella inicia y termina la actividad (como siempre);
//  • automático: la app la inicia sola cuando detecta que está caminando, aun
//    con la app cerrada, y la pausa / detiene / retoma según el movimiento.
//
// Dart puro: lo leen la pantalla de Perfil, el servicio en segundo plano de
// Android (otro isolate) y la app en iOS.

enum WalkRecordingMode {
  manual,
  automatic;

  bool get isAutomatic => this == WalkRecordingMode.automatic;

  /// Lee el valor guardado. Cualquier dato ausente o desconocido es manual: el
  /// modo automático solo se activa si la persona lo eligió.
  static WalkRecordingMode fromName(String? name) {
    for (final mode in values) {
      if (mode.name == name) return mode;
    }
    return WalkRecordingMode.manual;
  }
}
