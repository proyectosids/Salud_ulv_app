// ============================================================
// MAPAS 3D · tipos compartidos por los dos motores (archivo nuevo)
// ============================================================
//
// Qué es: lo común entre los dos motores 3D de prueba (vmap y maplibre). Cada
// motor implementa [Map3DBackend] (map_3d_vmap.dart y map_3d_maplibre.dart) y
// [Map3DWidget] (map_3d.dart) se encarga de todo lo demás: ubicación real,
// seguimiento de la cámara, avisos de error y el cambio seguro desde la
// pantalla. Así la lógica no se duplica y cambiar de motor no cambia la
// pantalla.
//
// Convenciones (para que el 3D se comporte como el mapa 2D):
//  • Los zoom que entran y salen de este archivo usan la escala de flutter_map
//    (teselas de 256 px). vmap usa 512 px, por eso resta 1; maplibre ya usa 256.
//  • Las coordenadas son LatLng de latlong2, como en el resto de la app.
//  • La ruta se dibuja como en el 2D: con los colores de la paleta elegida.

import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';

/// Estilo vectorial gratuito (OpenFreeMap, no pide clave) que incluye los
/// edificios extruidos (capa `building-3d`). Lo usan los dos motores.
const String map3DStyleUrl = 'https://tiles.openfreemap.org/styles/liberty';

/// Cómo se identifica la app ante los servidores de teselas.
const String map3DUserAgent = 'com.azaiulv.salud_ulv_app';

/// Zoom inicial (escala de flutter_map). Un punto menos que el 18 del 2D: con
/// la cámara inclinada se ve más lejos.
const double map3DDefaultZoom = 17;

/// Inclinación de la cámara en grados: en vivo (tracking) y al ver una ruta.
const double map3DTrackingPitch = 55;
const double map3DRoutePitch = 45;

/// Tiempo máximo que se espera a que cargue el estilo antes de avisar que el
/// mapa 3D no está disponible (sin conexión, servidor caído...).
const Duration map3DLoadTimeout = Duration(seconds: 25);

/// Lo que se dibuja en un momento dado. Es una foto: los motores no deben
/// modificar las listas.
@immutable
class Map3DScene {
  const Map3DScene({
    this.route = const [],
    this.liveSegment = const [],
    this.start,
    this.end,
    this.user,
    this.attributionBottomPadding = 0,
  });

  /// Ruta recorrida.
  final List<LatLng> route;

  /// Último tramo, que avanza junto al marcador en vivo (ver
  /// TrackingMapFollower). Se dibuja igual que [route].
  final List<LatLng> liveSegment;

  final LatLng? start;
  final LatLng? end;

  /// Ubicación real de la persona (null si todavía no se conoce o no se
  /// muestra).
  final LatLng? user;

  /// Cuánto se sube el crédito del mapa (obligatorio por las fuentes de datos)
  /// para que no lo tape lo que la pantalla ponga abajo, igual que en el 2D.
  final double attributionBottomPadding;
}

/// Avisos de un motor hacia [Map3DWidget].
class Map3DBackendEvents {
  const Map3DBackendEvents({
    required this.onReady,
    required this.onFailed,
    this.onResourceError,
  });

  /// El estilo cargó y el mapa ya se ve.
  final VoidCallback onReady;

  /// El motor no puede dibujar el mapa; [reason] es un texto para la persona.
  final void Function(String reason) onFailed;

  /// No se pudo descargar algo suelto (tesela, textos, iconos). No es motivo
  /// por sí solo para dejar el mapa.
  final VoidCallback? onResourceError;
}

/// Datos con los que se crea un motor.
class Map3DBackendConfig {
  const Map3DBackendConfig({
    required this.center,
    required this.zoom,
    required this.pitch,
    required this.interactive,
    required this.terrain,
    this.satellite = false,
    required this.events,
  });

  final LatLng center;

  /// Escala de flutter_map.
  final double zoom;

  /// Grados.
  final double pitch;

  /// false = el mapa no responde a gestos (vista de solo lectura).
  final bool interactive;

  /// Relieve del terreno (solo lo dibuja vmap con la GPU).
  final bool terrain;

  /// true = los edificios en 3D se dibujan sobre imágenes de satélite (estilo de
  /// map_3d_satellite_style.dart) en lugar del mapa vectorial.
  final bool satellite;

  final Map3DBackendEvents events;
}

/// Lo que cada motor 3D sabe hacer. Todo lo que no sea dibujar o mover la
/// cámara lo resuelve [Map3DWidget].
abstract class Map3DBackend {
  /// El mapa. Se llama en cada reconstrucción (hasta ~4 veces por segundo en
  /// vivo), así que debe ser barato.
  Widget build(BuildContext context, Map3DScene scene);

  /// Mueve la cámara de golpe, conservando inclinación y rotación. [zoom]
  /// (escala de flutter_map) null conserva el actual. Es lo que se usa para
  /// seguir a la persona paso a paso.
  void jumpTo(LatLng point, {double? zoom});

  /// Lo mismo, pero deslizando la cámara. Completa al llegar o si algo la
  /// interrumpe.
  Future<void> flyTo(LatLng point, {double? zoom});

  /// Encuadra todos los puntos (inclinación de vista de ruta).
  void fitPoints(List<LatLng> points);

  /// Se llama cuando el estilo del mapa acaba de cargar: descarta lo guardado
  /// de la ruta para volver a entregarla completa. Una ruta fija (la del
  /// progreso de una actividad) se entrega en la primera construcción, antes de
  /// que el estilo cargue, y no vuelve a cambiar; sin esto el motor podría
  /// quedarse sin dibujarla.
  void refreshScene() {}

  void dispose();
}

typedef Map3DBackendFactory = Map3DBackend Function(Map3DBackendConfig config);

// ─────────────────────────────────────────────────────────
// Utilidades puras (se prueban sin pantalla)
// ─────────────────────────────────────────────────────────

/// Guarda lo calculado para una ruta mientras no cambie. La ruta solo crece
/// (se le agregan puntos), así que basta comparar cuántos puntos tiene y los
/// extremos; evita reconvertir miles de puntos en cada actualización.
class Map3DRouteCache<T> {
  (int, LatLng?, LatLng?)? _signature;
  T? _value;

  /// Olvida lo guardado: la próxima vez se calcula de nuevo.
  void reset() {
    _signature = null;
    _value = null;
  }

  T resolve(List<LatLng> points, T Function(List<LatLng> points) build) {
    final signature = (
      points.length,
      points.isEmpty ? null : points.first,
      points.isEmpty ? null : points.last,
    );
    if (_signature != signature) {
      _value = build(points);
      _signature = signature;
    }
    return _value as T;
  }
}

/// Color como `#RRGGBB` (los estilos de MapLibre lo piden así).
String map3DHexColor(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// GeoJSON de una línea. Con menos de dos puntos no hay línea: se devuelve una
/// colección vacía (una LineString con un solo punto no es válida).
Map<String, Object?> map3DLineGeoJson(List<LatLng> points) {
  if (points.length < 2) {
    return const {'type': 'FeatureCollection', 'features': <Object?>[]};
  }
  return {
    'type': 'Feature',
    'properties': const <String, Object?>{},
    'geometry': {
      'type': 'LineString',
      // GeoJSON usa [longitud, latitud].
      'coordinates': [
        for (final point in points) [point.longitude, point.latitude],
      ],
    },
  };
}
