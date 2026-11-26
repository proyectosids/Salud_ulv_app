// ESTILOS DE MAPA (archivo nuevo)
//
// Los estilos que la persona puede elegir en el listado de mapas y en
// Perfil > Mapa (el que se abre siempre). Dart puro: antes el enum vivía en
// shared/widgets/map.dart; se movió aquí para que la preferencia guardada
// (core) no dependa de la capa de pantallas. map.dart lo vuelve a exportar, así
// que los imports existentes siguen funcionando.
//
// Planos (los dibuja MapWidget con flutter_map): normal, satélite, híbrido,
// oscuro y minimalista.
// 3D (los dibuja Map3DWidget), cada uno en versión plana (mapa vectorial) y
// "satélite" (sobre imágenes de satélite):
//  • vmap: vmap3D, vmapSatellite3D;
//  • vmap con relieve del terreno: vmapTerrain3D, vmapTerrainSatellite3D;
//  • MapLibre: maplibre3D, maplibreSatellite3D.
//
// El valor se guarda por su NOMBRE (no por su posición), así agregar estilos
// nuevos no cambia lo ya guardado.

enum MapStyle {
  normal,
  satellite,
  hybrid,
  dark,
  minimal,
  vmap3D,
  vmapSatellite3D,
  vmapTerrain3D,
  vmapTerrainSatellite3D,
  maplibre3D,
  maplibreSatellite3D;

  /// true = el estilo lo dibuja Map3DWidget en lugar de MapWidget.
  bool get is3D =>
      this == MapStyle.vmap3D ||
      this == MapStyle.vmapSatellite3D ||
      this == MapStyle.vmapTerrain3D ||
      this == MapStyle.vmapTerrainSatellite3D ||
      this == MapStyle.maplibre3D ||
      this == MapStyle.maplibreSatellite3D;

  /// true = el mapa 3D se dibuja sobre imágenes de satélite en lugar del mapa
  /// vectorial.
  bool get isSatellite3D =>
      this == MapStyle.vmapSatellite3D ||
      this == MapStyle.vmapTerrainSatellite3D ||
      this == MapStyle.maplibreSatellite3D;

  /// true = además de los edificios en 3D, el terreno tiene relieve.
  bool get hasTerrain =>
      this == MapStyle.vmapTerrain3D || this == MapStyle.vmapTerrainSatellite3D;

  /// El mapa plano al que se vuelve si un mapa 3D no puede cargarse: el de
  /// satélite si era uno satelital, el normal en los demás casos.
  MapStyle get flatFallback =>
      isSatellite3D ? MapStyle.satellite : MapStyle.normal;

  /// Lee el valor guardado. Cualquier dato ausente o desconocido (por ejemplo
  /// un estilo que ya no existe) es el mapa normal.
  static MapStyle fromName(String? name) {
    for (final style in values) {
      if (style.name == name) return style;
    }
    return MapStyle.normal;
  }
}
