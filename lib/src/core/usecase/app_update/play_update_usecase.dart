// AVISO DE ACTUALIZACIÓN (archivo nuevo): en Android el aviso lo muestra Google
// Play, así que la app no dibuja el suyo (siempre devuelve null). Un fallo (sin
// internet, app no instalada desde Play) nunca estorba.

import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/models/app_update.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/app_update_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/app_update_usecase.dart';

class PlayUpdateUseCase implements ICheckAppUpdateUseCase {
  const PlayUpdateUseCase(this.store);

  final IPlayStoreRepo store;

  @override
  Future<AppUpdate?> execute() async {
    try {
      if (await store.hasUpdate()) await store.startUpdate();
    } catch (error) {
      debugPrint('No se pudo revisar la actualización en Google Play: $error');
    }
    return null;
  }
}
