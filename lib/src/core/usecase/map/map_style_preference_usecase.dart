// MAPA PREDETERMINADO · CASO DE USO (archivo nuevo)
//
// Perfil > Mapa: leer y cambiar el estilo de mapa que se abre siempre. La
// pantalla de actividades y la de ruta recorrida lo usan como punto de
// partida; dentro de ellas la persona puede cambiarlo solo por esa vez con el
// botón de estilos del mapa, sin tocar lo guardado.

import 'package:salud_ulv_app/src/core/models/map_style.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/map_preferences_repo.dart';

class MapStylePreferenceUseCase {
  const MapStylePreferenceUseCase(this._preferences);

  final IMapPreferencesRepo _preferences;

  Future<MapStyle> current() => _preferences.loadMapStyle();

  Future<void> change(MapStyle style) => _preferences.saveMapStyle(style);
}
