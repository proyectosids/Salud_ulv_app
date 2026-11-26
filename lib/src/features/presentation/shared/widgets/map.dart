import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_location_marker/flutter_map_location_marker.dart';
import 'package:latlong2/latlong.dart';
import 'package:salud_ulv_app/src/core/models/map_style.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/glass_surface.dart';
import 'package:salud_ulv_app/src/features/services/map_tile_cache_service.dart';
import 'package:url_launcher/url_launcher.dart';

// CAMBIO (mapa predeterminado): MapStyle ahora vive en core/models/map_style.dart
// y se vuelve a exportar aquí para no romper los imports de map.dart.
export 'package:salud_ulv_app/src/core/models/map_style.dart';

// ─────────────────────────────────────────────────────────
// Configuración general
// ─────────────────────────────────────────────────────────

const String _mapUserAgentPackageName = 'com.azaiulv.salud_ulv_app';
const LatLng _defaultMapCenter = LatLng(23.6345, -102.5528);
const int mapTilePanBuffer = 0;

// La clave CARTO se carga desde .env.
// dotenv.load() debe ejecutarse antes de construir la aplicación.
String get _osmApiKey => dotenv.env['OSM_CARTO_API_KEY'] ?? '';

// CAMBIO (mapas 3D): estos colores estaban escritos dentro de MapWidget; ahora
// son constantes públicas para que el mapa 3D (map_3d*.dart) dibuje la ruta y
// la ubicación exactamente igual que el 2D. Los valores no cambiaron.
const Color mapRouteColor = Colors.blueAccent;
const Color mapRouteBorderColor = Colors.white;
const Color mapUserLocationColor = Colors.blue; // el del marcador del plugin

// ─────────────────────────────────────────────────────────
// Estilos disponibles
// ─────────────────────────────────────────────────────────

// CAMBIO (mapas 3D + mapa predeterminado): el enum MapStyle (con is3D y
// fromName) se movió a core/models/map_style.dart para que la preferencia
// guardada (Perfil > Mapa) no dependa de esta capa. Se vuelve a exportar arriba
// (export), así los imports existentes de map.dart siguen viendo MapStyle.
//
// vmap3D, vmapTerrain3D y maplibre3D son los estilos 3D. No los dibuja
// MapWidget (flutter_map no inclina la cámara) sino Map3DWidget
// (shared/widgets/map_3d.dart). Si un estilo 3D llegara a MapWidget se dibuja
// el mapa normal, así el listado nunca deja un mapa en blanco.

// ─────────────────────────────────────────────────────────
// Modelo de fuente de tiles
// ─────────────────────────────────────────────────────────

class MapTileSource {
  final String urlTemplate;
  final int maxNativeZoom;
  final String attribution;
  final String attributionUrl;

  const MapTileSource({
    required this.urlTemplate,
    required this.maxNativeZoom,
    required this.attribution,
    required this.attributionUrl,
  });
}

// ─────────────────────────────────────────────────────────
// Fuentes CARTO y satélite Esri
// ─────────────────────────────────────────────────────────

final MapTileSource openStreetMapTileSource = MapTileSource(
  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  maxNativeZoom: 19,
  attribution: '© OpenStreetMap contributors',
  attributionUrl: 'https://www.openstreetmap.org/copyright',
);

const MapTileSource satelliteTileSource = MapTileSource(
  urlTemplate:
      'https://server.arcgisonline.com/ArcGIS/rest/services/'
      'World_Imagery/MapServer/tile/{z}/{y}/{x}',
  maxNativeZoom: 19,
  attribution: 'Tiles © Esri',
  attributionUrl: 'https://www.esri.com/',
);

final MapTileSource darkTileSource = MapTileSource(
  urlTemplate:
      'https://basemaps.cartocdn.com/rastertiles/dark_all/{z}/{x}/{y}.png?key=$_osmApiKey',
  maxNativeZoom: 20,
  attribution: '© OpenStreetMap contributors, © CARTO',
  attributionUrl: 'https://carto.com/attributions',
);

final MapTileSource minimalTileSource = MapTileSource(
  urlTemplate:
      'https://basemaps.cartocdn.com/rastertiles/light_nolabels/{z}/{x}/{y}.png?key=$_osmApiKey',
  maxNativeZoom: 20,
  attribution: '© OpenStreetMap contributors, © CARTO',
  attributionUrl: 'https://carto.com/attributions',
);

// ─────────────────────────────────────────────────────────
// Obtener fuente según estilo
// ─────────────────────────────────────────────────────────

MapTileSource _sourceForStyle(MapStyle style) {
  switch (style) {
    case MapStyle.normal:
      return openStreetMapTileSource;
    case MapStyle.satellite:
    case MapStyle.hybrid:
      return satelliteTileSource;
    case MapStyle.dark:
      return darkTileSource;
    case MapStyle.minimal:
      return minimalTileSource;
    case MapStyle.vmap3D:
    case MapStyle.vmapTerrain3D:
    case MapStyle.maplibre3D:
      // CAMBIO (mapas 3D): un estilo 3D no se dibuja aquí; si llega, mapa normal.
      return openStreetMapTileSource;
    case MapStyle.vmapSatellite3D:
    case MapStyle.vmapTerrainSatellite3D:
    case MapStyle.maplibreSatellite3D:
      // Lo mismo, pero los 3D satelitales caen al satélite plano.
      return satelliteTileSource;
  }
}

// ─────────────────────────────────────────────────────────
// MapWidget
//
// No contiene el botón para cambiar estilos.
// El estilo se recibe desde la vista mediante mapStyle.
// ─────────────────────────────────────────────────────────

//
// CAMBIOS (seguimiento en vivo de la pantalla de tracking): los parámetros
// positionStream, alignPositionStream, alignPositionOnUpdate, liveSegment,
// liveUpdateInterval y onPositionChanged son OPCIONALES. Sin ellos el mapa se
// comporta igual que antes (ruta de resumen, inicio de Actividades, etc.).
// Con ellos, el marcador, la cámara y la punta de la ruta se deslizan entre las
// ubicaciones en lugar de saltar (ver TrackingMapFollower).
class MapWidget extends StatelessWidget {
  final MapController mapController;
  final LatLng? startPoint;
  final LatLng? endPoint;
  final LatLng? initialCenter;
  final List<LatLng> routePoints;
  final bool interactive;
  final VoidCallback? mapReady;
  final double pointSize;
  final MapStyle mapStyle;
  final bool showCurrentLocation;

  /// Posiciones propias para el marcador (en lugar del GPS del plugin).
  final Stream<LocationMarkerPosition?>? positionStream;

  /// Peticiones de alinear la cámara con el marcador (valor = zoom, null
  /// conserva el actual).
  final Stream<double?>? alignPositionStream;

  /// Si la cámara acompaña al marcador en cada actualización.
  final AlignOnUpdate alignPositionOnUpdate;

  /// Último tramo de la ruta que avanza junto al marcador. Se dibuja con el
  /// mismo estilo que [routePoints].
  final ValueListenable<List<LatLng>>? liveSegment;

  /// Cada cuánto llegan posiciones por [positionStream]; es lo que dura la
  /// animación del marcador y de la cámara entre una y otra.
  final Duration liveUpdateInterval;

  /// Se llama cuando cambia la cámara; [hasGesture] es true si la movió la
  /// persona (arrastrar, acercar, alejar) y no el programa.
  final void Function(MapCamera camera, bool hasGesture)? onPositionChanged;

  /// Sube la atribución del proveedor (obligatoria) esta cantidad de píxeles,
  /// para que no quede tapada por controles que se dibujan encima del mapa.
  final double attributionBottomPadding;

  const MapWidget({
    super.key,
    required this.mapController,
    this.startPoint,
    this.endPoint,
    this.initialCenter,
    this.routePoints = const [],
    this.interactive = true,
    this.mapReady,
    this.pointSize = 26,
    this.mapStyle = MapStyle.normal,
    this.showCurrentLocation = true,
    this.positionStream,
    this.alignPositionStream,
    this.alignPositionOnUpdate = AlignOnUpdate.never,
    this.liveSegment,
    this.liveUpdateInterval = const Duration(milliseconds: 250),
    this.onPositionChanged,
    this.attributionBottomPadding = 0,
  });

  Polyline _routePolyline(List<LatLng> points) => Polyline(
    points: points,
    strokeWidth: 5,
    color: mapRouteColor,
    borderStrokeWidth: 2,
    borderColor: mapRouteBorderColor,
  );

  List<Widget> _buildMapLayers() {
    final MapTileSource source = _sourceForStyle(mapStyle);

    final List<Widget> layers = [
      _CachedNetworkTileLayer(source: source),
    ];

    // Etiquetas y límites sobre las imágenes satelitales.
    if (mapStyle == MapStyle.hybrid) {
      layers.add(
        TileLayer(
          urlTemplate:
              'https://server.arcgisonline.com/ArcGIS/rest/services/'
              'Reference/World_Boundaries_and_Places/MapServer/tile/'
              '{z}/{y}/{x}',
          userAgentPackageName: _mapUserAgentPackageName,
          maxNativeZoom: 19,
          tileProvider: NetworkTileProvider(
            cachingProvider: MapTileCacheService.provider,
            silenceExceptions: true,
          ),
        ),
      );
    }

    // Ruta.
    if (routePoints.length > 1) {
      layers.add(
        PolylineLayer(polylines: [_routePolyline(routePoints)]),
      );
    }

    // Último tramo de la ruta, que avanza junto al marcador (solo en vivo).
    // Es una capa aparte para que sus ~4 actualizaciones por segundo no
    // obliguen a recalcular toda la ruta.
    final liveSegment = this.liveSegment;
    if (liveSegment != null) {
      layers.add(
        ValueListenableBuilder<List<LatLng>>(
          valueListenable: liveSegment,
          builder: (context, segment, _) {
            if (segment.length < 2) return const SizedBox.shrink();
            return PolylineLayer(polylines: [_routePolyline(segment)]);
          },
        ),
      );
    }

    // Marcadores de inicio y destino.
    final List<Marker> markers = [];

    if (startPoint != null) {
      markers.add(
        Marker(
          point: startPoint!,
          width: pointSize,
          height: pointSize + 12,
          child: const RoutePin(
            icon: Icons.trip_origin,
            color: Colors.green,
          ),
        ),
      );
    }

    if (endPoint != null) {
      markers.add(
        Marker(
          point: endPoint!,
          width: pointSize,
          height: pointSize + 12,
          child: const RoutePin(
            icon: Icons.location_on,
            color: Colors.red,
          ),
        ),
      );
    }

    if (markers.isNotEmpty) {
      layers.add(MarkerLayer(markers: markers));
    }

    // Ubicación actual. En vivo (positionStream) el marcador y la cámara se
    // mueven en pasos lineales de [liveUpdateInterval]: con la curva por
    // defecto cada paso aceleraría y frenaría y se notaría un pulso.
    if (showCurrentLocation) {
      layers.add(
        positionStream == null
            ? CurrentLocationLayer()
            : CurrentLocationLayer(
                positionStream: positionStream,
                alignPositionStream: alignPositionStream,
                alignPositionOnUpdate: alignPositionOnUpdate,
                moveAnimationDuration: liveUpdateInterval,
                moveAnimationCurve: Curves.linear,
                alignPositionAnimationDuration: liveUpdateInterval,
                alignPositionAnimationCurve: Curves.linear,
                positionThreshold: 0.5,
              ),
      );
    }

    // Atribución del proveedor.
    final attribution = RichAttributionWidget(
      attributions: [
        TextSourceAttribution(
          source.attribution,
          onTap: () async {
            final Uri uri = Uri.parse(source.attributionUrl);
            if (await canLaunchUrl(uri)) {
              await launchUrl(uri);
            }
          },
        ),
        if (mapStyle == MapStyle.hybrid)
          TextSourceAttribution(
            'Reference labels © Esri',
            onTap: () async {
              final Uri uri = Uri.parse('https://www.esri.com/');
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri);
              }
            },
          ),
      ],
    );

    layers.add(
      attributionBottomPadding > 0
          ? Padding(
              padding: EdgeInsets.only(bottom: attributionBottomPadding),
              child: attribution,
            )
          : attribution,
    );

    return layers;
  }

  // Ajusta la cámara para mostrar toda la ruta.
  void fitRouteToScreen() {
    final List<LatLng> points = [
      ...routePoints,
      if (startPoint != null) startPoint!,
      if (endPoint != null) endPoint!,
    ];

    if (points.isEmpty) return;

    if (points.length == 1) {
      mapController.move(points.first, 15);
      return;
    }

    final LatLngBounds bounds = LatLngBounds.fromPoints(points);

    mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.all(48),
        maxZoom: 17,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // CAMBIO: se quitó `debugPrint(_osmApiKey)`: imprimía la clave del mapa en
    // cada reconstrucción (ahora el mapa se reconstruye con más frecuencia).
    final LatLng center =
        initialCenter ?? startPoint ?? _defaultMapCenter;

    return FlutterMap(
      mapController: mapController,
      options: MapOptions(
        initialCenter: center,
        initialZoom: 13,
        interactionOptions: InteractionOptions(
          flags: interactive
              ? InteractiveFlag.all
              : InteractiveFlag.none,
        ),
        onMapReady: mapReady,
        onPositionChanged: onPositionChanged,
      ),
      children: _buildMapLayers(),
    );
  }
}

// ─────────────────────────────────────────────────────────
// Capa de tiles con caché
// ─────────────────────────────────────────────────────────

class _CachedNetworkTileLayer extends StatelessWidget {
  final MapTileSource source;

  const _CachedNetworkTileLayer({
    required this.source,
  });

  @override
  Widget build(BuildContext context) {
    return TileLayer(
      urlTemplate: source.urlTemplate,
      userAgentPackageName: _mapUserAgentPackageName,
      maxNativeZoom: source.maxNativeZoom,
      panBuffer: mapTilePanBuffer,
      tileProvider: NetworkTileProvider(
        cachingProvider: MapTileCacheService.provider,
        silenceExceptions: true,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// Marcador de inicio y destino
//
// CAMBIO (mapas 3D): antes era privado (_RoutePin); ahora es público para que
// el mapa 3D de vmap use los mismos pines. No cambió su aspecto.
// ─────────────────────────────────────────────────────────

class RoutePin extends StatelessWidget {
  final IconData icon;
  final Color color;

  const RoutePin({
    super.key,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Icon(
      icon,
      color: color,
      size: 30,
      shadows: const [
        Shadow(
          color: Colors.black38,
          blurRadius: 5,
          offset: Offset(0, 2),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────
// Botón independiente para seleccionar estilo
//
// Puedes colocarlo en cualquier parte de tu vista.
// No está adherido a MapWidget.
// ─────────────────────────────────────────────────────────

// CAMBIO (mapa predeterminado): el nombre, el icono y las entradas del menú de
// estilos eran métodos privados del botón; ahora son funciones públicas para que
// Perfil > Mapa muestre exactamente el mismo listado que el botón del mapa.
// Los nombres y los iconos de los estilos planos no cambiaron.

String mapStyleName(MapStyle style) {
  switch (style) {
    case MapStyle.normal:
      return 'Normal';
    case MapStyle.satellite:
      return 'Satélite';
    case MapStyle.hybrid:
      return 'Híbrido';
    case MapStyle.dark:
      return 'Oscuro';
    case MapStyle.minimal:
      return 'Minimalista';
    case MapStyle.vmap3D:
      return '3D · Vmap';
    case MapStyle.vmapSatellite3D:
      return '3D · Vmap satélite';
    case MapStyle.vmapTerrain3D:
      return '3D · Vmap relieve';
    case MapStyle.vmapTerrainSatellite3D:
      return '3D · Vmap relieve satélite';
    case MapStyle.maplibre3D:
      return '3D · MapLibre';
    case MapStyle.maplibreSatellite3D:
      return '3D · MapLibre satélite';
  }
}

IconData mapStyleIcon(MapStyle style) {
  switch (style) {
    case MapStyle.normal:
      return Icons.map_outlined;
    case MapStyle.satellite:
      return Icons.satellite_alt_outlined;
    case MapStyle.hybrid:
      return Icons.layers_outlined;
    case MapStyle.dark:
      return Icons.dark_mode_outlined;
    case MapStyle.minimal:
      return Icons.layers_clear_outlined;
    case MapStyle.vmap3D:
      return Icons.view_in_ar_outlined;
    case MapStyle.vmapSatellite3D:
      return Icons.public_outlined;
    case MapStyle.vmapTerrain3D:
      return Icons.terrain_outlined;
    case MapStyle.vmapTerrainSatellite3D:
      return Icons.landscape_outlined;
    case MapStyle.maplibre3D:
      return Icons.location_city_outlined;
    case MapStyle.maplibreSatellite3D:
      return Icons.satellite_outlined;
  }
}

/// Las entradas del menú de estilos: los planos, una línea y los 3D. [selected]
/// lleva la marca.
List<PopupMenuEntry<MapStyle>> mapStyleMenuEntries(
  BuildContext context,
  MapStyle selected,
) {
  final List<PopupMenuEntry<MapStyle>> entries = [];
  const List<MapStyle> styles = MapStyle.values;
  for (int i = 0; i < styles.length; i++) {
    final MapStyle style = styles[i];
    if (style.is3D && i > 0 && !styles[i - 1].is3D) {
      entries.add(const PopupMenuDivider());
    }
    entries.add(
      PopupMenuItem<MapStyle>(
        value: style,
        child: Row(
          children: [
            Icon(
              mapStyleIcon(style),
              size: 20,
              color: style == selected
                  ? Theme.of(context).colorScheme.tertiary
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(mapStyleName(style))),
            if (style == selected) const Icon(Icons.check, size: 18),
          ],
        ),
      ),
    );
  }
  return entries;
}

class MapStyleButton extends StatelessWidget {
  final MapStyle selectedStyle;
  final ValueChanged<MapStyle> onStyleChanged;

  /// CAMBIO: null (por defecto) = botón circular como antes. Con un valor el
  /// botón es un cuadrado de esas esquinas (pantalla de tracking).
  final BorderRadius? borderRadius;

  /// CAMBIO: true = el botón usa el fondo de cristal (GlassSurface) en lugar
  /// del fondo sólido. Solo tiene efecto junto con [borderRadius] (cuadrado).
  /// Por defecto false: las demás pantallas no cambian.
  final bool glass;

  const MapStyleButton({
    super.key,
    required this.selectedStyle,
    required this.onStyleChanged,
    this.borderRadius,
    this.glass = false,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<MapStyle>(
      tooltip: 'Cambiar estilo del mapa',
      initialValue: selectedStyle,
      onSelected: onStyleChanged,
      // CAMBIO (mapas 3D): una línea separa los mapas planos de los 3D.
      itemBuilder: (BuildContext context) =>
          mapStyleMenuEntries(context, selectedStyle),
      child: glass && borderRadius != null
          ? GlassSurface(
              radius: borderRadius!.topLeft.x,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Icon(mapStyleIcon(selectedStyle)),
              ),
            )
          : Material(
              elevation: 4,
              color: Theme.of(context).colorScheme.surface,
              shape: borderRadius == null
                  ? const CircleBorder()
                  : RoundedRectangleBorder(borderRadius: borderRadius!),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Icon(mapStyleIcon(selectedStyle)),
              ),
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// Botón de acción sobre el mapa (archivo: se agregó para la pantalla de
// tracking). Mismo aspecto que MapStyleButton, con forma cuadrada redondeada;
// sirve para "centrar en mi ubicación" y similares.
// ─────────────────────────────────────────────────────────

class MapActionButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;

  /// true = el botón está "activo" (p. ej. el mapa sigue al usuario) y el
  /// icono se resalta.
  final bool highlighted;
  final BorderRadius borderRadius;

  /// true = fondo de cristal (GlassSurface) en lugar del fondo sólido.
  final bool glass;

  /// Con un valor, en lugar del icono se muestra un anillo de progreso (0 a 1;
  /// [indeterminateProgress] si no se sabe cuánto falta). Mientras tanto el
  /// botón no recibe toques. Null = icono normal.
  final double? progress;

  /// Valor de [progress] para "cargando" sin porcentaje.
  static const double indeterminateProgress = -1;

  const MapActionButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.highlighted = false,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.glass = false,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // success se lee bien sobre la superficie clara y la oscura
    // (tertiary en tema oscuro es un azul casi negro).
    final busy = progress != null;
    final content = Padding(
      padding: const EdgeInsets.all(14),
      child: busy
          ? SizedBox.square(
              dimension: 24,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  value: progress! < 0 ? null : progress,
                  color: context.colors.success,
                ),
              ),
            )
          : Icon(icon, color: highlighted ? context.colors.success : null),
    );

    return Tooltip(
      message: tooltip ?? '',
      child: glass
          ? GlassSurface(
              radius: borderRadius.topLeft.x,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  customBorder: RoundedRectangleBorder(
                    borderRadius: borderRadius,
                  ),
                  onTap: busy ? null : onPressed,
                  child: content,
                ),
              ),
            )
          : Material(
              elevation: 4,
              color: scheme.surface,
              shape: RoundedRectangleBorder(borderRadius: borderRadius),
              child: InkWell(
                customBorder: RoundedRectangleBorder(borderRadius: borderRadius),
                onTap: busy ? null : onPressed,
                child: content,
              ),
            ),
    );
  }
}