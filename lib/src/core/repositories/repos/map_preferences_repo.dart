// MAPA PREDETERMINADO · PREFERENCIA (archivo nuevo)
//
// El estilo de mapa que la persona eligió en Perfil > Mapa para verlo siempre
// (en la pantalla de actividades y en la ruta recorrida). Se guarda en el
// dispositivo, igual que el tema de la app y el modo de registro de caminatas.

import 'package:salud_ulv_app/src/core/models/map_style.dart';

abstract class IMapPreferencesRepo {
  /// Estilo guardado; el mapa normal si nunca se eligió o si lo guardado ya no
  /// existe.
  Future<MapStyle> loadMapStyle();

  /// Guarda el estilo. Lanza si no se pudo guardar, para que quien lo pidió no
  /// crea que quedó guardado.
  Future<void> saveMapStyle(MapStyle style);
}
