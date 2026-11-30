import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_location_marker/flutter_map_location_marker.dart';
import 'package:latlong2/latlong.dart';
import 'package:salud_ulv_app/src/core/models/map_style.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/glass_surface.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_offline_notice.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/route_markers.dart';
import 'package:salud_ulv_app/src/features/services/map_tile_cache_service.dart';
import 'package:url_launcher/url_launcher.dart';

// CAMBIO (mapa predeterminado): MapStyle ahora vive en core/models/map_style.dart
// y se vuelve a exportar aquí para no romper los imports de map.dart.
export 'package:salud_ulv_app/src/core/models/map_style.dart';
export 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_offline_notice.dart';
export 'package:salud_ulv_app/src/features/presentation/shared/widgets/route_markers.dart';

// ─────────────────────────────────────────────────────────
// Configuración general
// ─────────────────────────────────────────────────────────

const String _mapUserAgentPackageName = 'com.azaiulv.salud_ulv_app';

/// Lo que muestran los mapas cuando no hay ubicación ni ruta: el campus de la
/// Universidad Linda Vista (Pueblo Nuevo Solistahuacán, Chiapas).
const LatLng mapDefaultCenter = LatLng(17.1782, -92.9112);

/// Zoom de [mapDefaultCenter]: se distinguen los edificios del campus.
const double mapDefaultCenterZoom = 17;

const int mapTilePanBuffer = 0;

// La clave CARTO se carga desde .env.
// dotenv.load() debe ejecutarse antes de construir la aplicación.
String get _osmApiKey => dotenv.env['OSM_CARTO_API_KEY'] ?? '';

// CAMBIO (ruta con colores del tema): la ruta ya no tiene un color fijo; sale de
// la paleta elegida (RoutePalette) según el fondo del mapa. Ver isDarkMap y
// routeColorsOf (route_markers.dart).

/// true = el estilo es oscuro o de satélite y la ruta usa los tonos claros.
bool isDarkMap(MapStyle style) =>
    style == MapStyle.dark ||
    style == MapStyle.satellite ||
    style == MapStyle.hybrid ||
    style.isSatellite3D;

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

/// CAMBIO (compartir actividad): crédito del proveedor de un estilo, para
/// escribirlo en la imagen.
String mapStyleAttribution(MapStyle style) => _sourceForStyle(style).attribution;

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

  /// CAMBIO (compartir actividad): estos cuatro parámetros son OPCIONALES y
  /// sirven para dibujar el mapa dentro de la imagen que se comparte; sin ellos
  /// el mapa se comporta igual que antes.
  /// Encuadre con el que se abre (en lugar de centro y zoom fijos).
  final CameraFit? initialCameraFit;

  /// false = sin el botón de atribución; quien lo use debe mostrar el crédito
  /// (ver [mapStyleAttribution]).
  final bool showAttribution;

  /// Ve cada tesela, para saber cuándo terminó de cargar el mapa.
  final TileBuilder? tileBuilder;

  /// false = una tesela que falla queda marcada con error en lugar de dibujarse
  /// transparente.
  final bool silenceTileErrors;

  /// Solo para pruebas: reemplaza la conexión del aviso de "sin conexión". El
  /// aviso solo existe con [silenceTileErrors] (quien quiere los errores los
  /// maneja por su cuenta).
  @visibleForTesting
  final TileConnection Function()? createConnection;

  const MapWidget({
    super.key,
    this.initialCameraFit,
    this.showAttribution = true,
    this.tileBuilder,
    this.silenceTileErrors = true,
    this.createConnection,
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

  Polyline _routePolyline(List<LatLng> points, RouteColors colors) => Polyline(
    points: points,
    strokeWidth: 5,
    color: colors.line,
    borderStrokeWidth: 2,
    borderColor: colors.casing,
  );

  Marker _routeMarker(LatLng point, RouteMarkerKind kind, RouteColors colors) =>
      Marker(
        point: point,
        width: pointSize + 4,
        height: pointSize + 4,
        child: RouteMarker(kind: kind, colors: colors),
      );

  List<Widget> _buildMapLayers(
    RouteColors routeColors,
    TileConnection? connection,
  ) {
    final MapTileSource source = _sourceForStyle(mapStyle);

    final List<Widget> layers = [
      _CachedNetworkTileLayer(
        source: source,
        tileBuilder: tileBuilder,
        silenceExceptions: silenceTileErrors,
        connection: connection,
      ),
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
          tileBuilder: tileBuilder,
          reset: connection?.reset,
          tileProvider: NetworkTileProvider(
            httpClient: connection?.client,
            cachingProvider: MapTileCacheService.provider,
            silenceExceptions: silenceTileErrors,
          ),
        ),
      );
    }

    // Ruta.
    if (routePoints.length > 1) {
      layers.add(
        PolylineLayer(
          polylines: [_routePolyline(routePoints, routeColors)],
        ),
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
            return PolylineLayer(
              polylines: [_routePolyline(segment, routeColors)],
            );
          },
        ),
      );
    }

    // Marcadores de inicio y destino; el de destino queda encima.
    final List<Marker> markers = [
      if (startPoint != null)
        _routeMarker(startPoint!, RouteMarkerKind.start, routeColors),
      if (endPoint != null)
        _routeMarker(endPoint!, RouteMarkerKind.end, routeColors),
    ];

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

    // Aviso de "sin conexión", encima de la ruta y los marcadores.
    if (connection != null) {
      layers.add(
        MapOfflineNotice(
          connection: connection,
          showRetry: interactive,
          bottomPadding: attributionBottomPadding,
        ),
      );
    }

    if (!showAttribution) return layers;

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
    if (!silenceTileErrors) return _buildMap(context, null);

    return MapConnectionScope(create: createConnection, builder: _buildMap);
  }

  Widget _buildMap(BuildContext context, TileConnection? connection) {
    final LatLng? knownCenter = initialCenter ?? startPoint;

    return FlutterMap(
      mapController: mapController,
      options: MapOptions(
        initialCenter: knownCenter ?? mapDefaultCenter,
        initialZoom: knownCenter == null ? mapDefaultCenterZoom : 13,
        initialCameraFit: initialCameraFit,
        interactionOptions: InteractionOptions(
          flags: interactive
              ? InteractiveFlag.all
              : InteractiveFlag.none,
        ),
        onMapReady: mapReady,
        onPositionChanged: onPositionChanged,
      ),
      children: _buildMapLayers(
        routeColorsOf(context, darkMap: isDarkMap(mapStyle)),
        connection,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// Capa de tiles con caché
// ─────────────────────────────────────────────────────────

class _CachedNetworkTileLayer extends StatelessWidget {
  final MapTileSource source;
  final TileBuilder? tileBuilder;
  final bool silenceExceptions;
  final TileConnection? connection;

  const _CachedNetworkTileLayer({
    required this.source,
    this.tileBuilder,
    this.silenceExceptions = true,
    this.connection,
  });

  @override
  Widget build(BuildContext context) {
    return TileLayer(
      urlTemplate: source.urlTemplate,
      userAgentPackageName: _mapUserAgentPackageName,
      maxNativeZoom: source.maxNativeZoom,
      panBuffer: mapTilePanBuffer,
      tileBuilder: tileBuilder,
      reset: connection?.reset,
      tileProvider: NetworkTileProvider(
        httpClient: connection?.client,
        cachingProvider: MapTileCacheService.provider,
        silenceExceptions: silenceExceptions,
      ),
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
///
/// CAMBIO (compartir actividad): [styles] permite ofrecer solo algunos.
List<PopupMenuEntry<MapStyle>> mapStyleMenuEntries(
  BuildContext context,
  MapStyle selected, {
  List<MapStyle> styles = MapStyle.values,
}) {
  final List<PopupMenuEntry<MapStyle>> entries = [];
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

  /// CAMBIO (compartir actividad): estilos que ofrece el menú; por defecto,
  /// todos.
  final List<MapStyle> styles;

  const MapStyleButton({
    super.key,
    this.styles = MapStyle.values,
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
          mapStyleMenuEntries(context, selectedStyle, styles: styles),
      child: glass && borderRadius != null
          ? GlassSurface(
              radius: borderRadius!.topLeft.x,
              child: Padding(
                padding: const EdgeInsets.all(14),
                // CAMBIO (toques suaves): icono con color de la paleta.
                child: Icon(
                  mapStyleIcon(selectedStyle),
                  color: context.colors.secondary,
                ),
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
          // CAMBIO (toques suaves): sobre cristal, icono con color de la
          // paleta.
          : Icon(
              icon,
              color: highlighted
                  ? context.colors.success
                  : (glass ? context.colors.secondary : null),
            ),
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