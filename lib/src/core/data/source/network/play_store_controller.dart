// AVISO DE ACTUALIZACIÓN (archivo nuevo): Google Play In-App Updates. Solo
// responde en apps instaladas desde Google Play.

import 'package:in_app_update/in_app_update.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/app_update_repo.dart';

class PlayStoreController implements IPlayStoreRepo {
  @override
  Future<bool> hasUpdate() async {
    final info = await InAppUpdate.checkForUpdate();
    return switch (info.updateAvailability) {
      UpdateAvailability.updateAvailable => info.immediateUpdateAllowed,
      // Se cerró la app a media actualización: Google pide retomarla.
      UpdateAvailability.developerTriggeredUpdateInProgress => true,
      _ => false,
    };
  }

  @override
  Future<void> startUpdate() async {
    await InAppUpdate.performImmediateUpdate();
  }
}
