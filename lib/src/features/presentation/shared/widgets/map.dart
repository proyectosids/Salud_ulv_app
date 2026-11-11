import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_location_marker/flutter_map_location_marker.dart';
import 'package:latlong2/latlong.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/services/map_tile_cache_service.dart';
import 'package:url_launcher/url_launcher.dart';

// ─────────────────────────────────────────────────────────
// Configuración general
// ─────────────────────────────────────────────────────────

const String _mapUserAgentPackageName = 'com.azaiulv.salud_ulv_app';
const LatLng _defaultMapCenter = LatLng(23.6345, -102.5528);
const int mapTilePanBuffer = 0;

// La clave CARTO se carga desde .env.
// dotenv.load() debe ejecutarse antes de construir la aplicación.
String get _osmApiKey => dotenv.env['OSM_CARTO_API_KEY'] ?? '';

// ─────────────────────────────────────────────────────────
// Estilos disponibles
// ─────────────────────────────────────────────────────────

enum MapStyle {
  normal,
  satellite,
  hybrid,
  dark,
  minimal,
}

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
  urlTemplate:
      'https://basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png?key=cb1_4wz7_1_1020994f2cbd211800ea7c9a',
  maxNativeZoom: 20,
  attribution: '© OpenStreetMap contributors, © CARTO',
  attributionUrl: 'https://carto.com/attributions',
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
  }
}

// ─────────────────────────────────────────────────────────
// MapWidget
//
// No contiene el botón para cambiar estilos.
// El estilo se recibe desde la vista mediante mapStyle.
// ─────────────────────────────────────────────────────────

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
  });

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
        PolylineLayer(
          polylines: [
            Polyline(
              points: routePoints,
              strokeWidth: 5,
              color: Colors.blueAccent,
              borderStrokeWidth: 2,
              borderColor: Colors.white,
            ),
          ],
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
          child: const _RoutePin(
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
          child: const _RoutePin(
            icon: Icons.location_on,
            color: Colors.red,
          ),
        ),
      );
    }

    if (markers.isNotEmpty) {
      layers.add(MarkerLayer(markers: markers));
    }

    // Ubicación actual.
    if (showCurrentLocation) {
      layers.add(CurrentLocationLayer());
    }

    // Atribución del proveedor.
    layers.add(
      RichAttributionWidget(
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
      ),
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
    debugPrint(_osmApiKey);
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
// ─────────────────────────────────────────────────────────

class _RoutePin extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _RoutePin({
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

class MapStyleButton extends StatelessWidget {
  final MapStyle selectedStyle;
  final ValueChanged<MapStyle> onStyleChanged;

  const MapStyleButton({
    super.key,
    required this.selectedStyle,
    required this.onStyleChanged,
  });

  String _styleName(MapStyle style) {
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
    }
  }

  IconData _styleIcon(MapStyle style) {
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
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<MapStyle>(
      tooltip: 'Cambiar estilo del mapa',
      initialValue: selectedStyle,
      onSelected: onStyleChanged,
      itemBuilder: (BuildContext context) {
        return MapStyle.values.map((MapStyle style) {
          return PopupMenuItem<MapStyle>(
            value: style,
            child: Row(
              children: [
                Icon(
                  _styleIcon(style),
                  size: 20,
                  color: style == selectedStyle
                      ? Theme.of(context).colorScheme.tertiary
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(_styleName(style))),
                if (style == selectedStyle)
                  const Icon(Icons.check, size: 18),
              ],
            ),
          );
        }).toList();
      },
      child: Material(
        elevation: 4,
        color: Theme.of(context).colorScheme.surface,
        shape: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Icon(_styleIcon(selectedStyle)),
        ),
      ),
    );
  }
}