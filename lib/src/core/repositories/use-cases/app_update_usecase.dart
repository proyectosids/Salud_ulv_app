// AVISO DE ACTUALIZACIÓN (archivo nuevo).

import 'package:salud_ulv_app/src/core/models/app_update.dart';

abstract class ICheckAppUpdateUseCase {
  /// La versión nueva que la app debe anunciar, o null si no hay nada que
  /// mostrar (en Android el aviso lo pone Google Play).
  Future<AppUpdate?> execute();
}
