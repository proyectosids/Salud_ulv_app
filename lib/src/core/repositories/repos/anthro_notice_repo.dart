// Aviso "Datos antropométricos compartidos con Salud ULV" (archivo nuevo).
//
// El envío puede ocurrir con la app cerrada (12 am), así que el aviso se deja
// guardado y se muestra la siguiente vez que la persona tiene la app abierta.

abstract class IAnthroSharedNoticeRepo {
  /// Deja un aviso pendiente para esa persona.
  Future<void> markPending(String userUUID);

  /// true si había un aviso pendiente; al leerlo se da por mostrado.
  Future<bool> take(String userUUID);
}
