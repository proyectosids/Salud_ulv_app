// AVISO DE ACTUALIZACIÓN (archivo nuevo).

import 'package:salud_ulv_app/src/core/models/app_update.dart';

abstract class IAppStoreRepo {
  /// Lo publicado para [bundleId]; null si la tienda no lo tiene.
  Future<AppUpdate?> getPublished(String bundleId);
}

/// Google Play: la pantalla de actualización es de la propia tienda.
abstract class IPlayStoreRepo {
  /// Hay una versión nueva (o una actualización que quedó a medias).
  Future<bool> hasUpdate();

  /// Abre la pantalla de Google Play. Se puede cerrar sin actualizar.
  Future<void> startUpdate();
}
