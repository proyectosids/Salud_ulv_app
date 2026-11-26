// UC-202 · AVISOS SUELTOS DE LA CAMINATA (archivo nuevo)
//
// Contrato para mostrar avisos del sistema cuando la supervisión pausa, reanuda
// o detiene la caminata por su cuenta (p. ej. "En pausa por falta de
// movimiento"). Son notificaciones sueltas, distintas de la notificación fija
// del servicio de Android, que ya muestra el estado en curso.

import 'package:salud_ulv_app/src/core/models/walk_session.dart';

abstract class IActivityEventNotifier {
  /// Prepara los avisos y, si el sistema lo exige (iOS), pide el permiso. Se
  /// llama al iniciar la actividad, cuando la app está visible y puede
  /// mostrar el diálogo del sistema.
  Future<void> prepare();

  /// Muestra, actualiza o retira el aviso que corresponda al [event].
  Future<void> show(WalkSessionEvent event);
}
