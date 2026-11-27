// ONBOARDING · REPOSITORIO (archivo nuevo)
//
// Marca de "bienvenida pendiente": se guarda en el teléfono al crear una cuenta
// y se borra cuando la persona termina u omite el onboarding.

abstract class IOnboardingRepo {
  /// Correo de la cuenta que tiene la bienvenida pendiente; null si no hay.
  Future<String?> loadPendingAccount();

  /// Deja pendiente la bienvenida de la cuenta con ese correo.
  Future<void> savePendingAccount(String email);

  Future<void> clearPendingAccount();
}
