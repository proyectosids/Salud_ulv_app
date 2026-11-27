// ONBOARDING · CASO DE USO (archivo nuevo)
//
// Decide si a la persona con sesión abierta le toca ver la bienvenida: solo si
// su correo es el de una cuenta recién creada en este teléfono.

import 'package:salud_ulv_app/src/core/repositories/repos/onboarding_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';

/// Los correos se comparan sin espacios ni mayúsculas.
String normalizeOnboardingEmail(String email) => email.trim().toLowerCase();

class OnboardingUseCase {
  const OnboardingUseCase(this._onboarding, this._session, this._users);

  final IOnboardingRepo _onboarding;
  final ICurrentUserSession _session;
  final IUsersLocalRepo _users;

  Future<bool> isPending() async {
    final pending = await _onboarding.loadPendingAccount();
    if (pending == null) return false;

    final userUUID = await _session.getCurrentUserUUID();
    if (userUUID == null) return false;

    final email = (await _users.getUser(userUUID))?.email;
    if (email == null) return false;

    return normalizeOnboardingEmail(email) == pending;
  }

  Future<void> complete() => _onboarding.clearPendingAccount();
}
