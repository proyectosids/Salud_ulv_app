// ONBOARDING · ALMACÉN (archivo nuevo)
//
// Guarda la marca de bienvenida pendiente en SharedPreferences (igual que
// MapPreferencesStore y el tema de la app).

import 'package:salud_ulv_app/src/core/repositories/repos/onboarding_repo.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OnboardingStore implements IOnboardingRepo {
  const OnboardingStore();

  static const pendingAccountKey = 'onboarding_pending_account';

  @override
  Future<String?> loadPendingAccount() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(pendingAccountKey);
  }

  @override
  Future<void> savePendingAccount(String email) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(pendingAccountKey, email);
  }

  @override
  Future<void> clearPendingAccount() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(pendingAccountKey);
  }
}
