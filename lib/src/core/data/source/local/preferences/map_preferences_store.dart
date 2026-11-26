// MAPA PREDETERMINADO · ALMACÉN (archivo nuevo)
//
// Guarda el estilo de mapa elegido en SharedPreferences (igual que
// ExercisePreferencesStore y el tema de la app). Se guarda el NOMBRE del estilo
// (no su posición): agregar estilos nuevos no cambia lo ya guardado, y un
// nombre desconocido se lee como el mapa normal.
//
// Solo lo usa la app (no el servicio en segundo plano), así que no hace falta
// recargar las preferencias en cada lectura.

import 'package:salud_ulv_app/src/core/models/map_style.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/map_preferences_repo.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MapPreferencesStore implements IMapPreferencesRepo {
  const MapPreferencesStore();

  static const mapStyleKey = 'map_style';

  @override
  Future<MapStyle> loadMapStyle() async {
    final preferences = await SharedPreferences.getInstance();
    return MapStyle.fromName(preferences.getString(mapStyleKey));
  }

  @override
  Future<void> saveMapStyle(MapStyle style) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(mapStyleKey, style.name);
    if (!saved) {
      throw StateError('No se pudo guardar el estilo de mapa ${style.name}.');
    }
  }
}
