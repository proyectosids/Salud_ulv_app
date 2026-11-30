// ============================================================
// MAPA 3D · motor vmap (archivo nuevo)
// ============================================================
//
// vmap (paquete `vmap`, licencia MIT) dibuja el mapa con la GPU de Flutter
// (Flutter GPU): edificios con volumen, inclinación de la cámara y, si se
// activa, relieve del terreno. No usa ningún SDK nativo de mapas ni canales de
// plataforma: todo es Dart.
//
// Notas de este motor:
//  • Los marcadores (inicio, fin y ubicación real) son widgets de Flutter.
//  • La ruta se dibuja con una capa GeoJSON de línea (borde y línea con los
//    colores de la paleta, como en el mapa 2D). El último tramo en vivo es otra fuente para que sus
//    actualizaciones no obliguen a recalcular toda la ruta.
//  • Si la GPU no está disponible (Android 9 o menor, por ejemplo) vmap dibuja
//    con el lienzo normal: se ve inclinado pero con edificios planos y sin
//    relieve. Eso NO es un error de la app, solo se anota en el log.
//  • Solo un fallo al cargar el estilo se avisa como "mapa no disponible"; los
//    fallos sueltos de teselas (mala señal) se ignoran, vmap los reintenta.

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_attribution.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_backend.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_satellite_style.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/route_markers.dart';
import 'package:vmap/vmap.dart';

class VmapBackend implements Map3DBackend {
  VmapBackend(this.config)
    : _controller = VmapController(
        VmapCamera(
          center: config.center,
          zoom: config.zoom - _zoomOffset,
          pitch: config.pitch,
        ),
      );

  final Map3DBackendConfig config;
  final VmapController _controller;

  // vmap mide el zoom con teselas de 512 px y flutter_map con 256 px: el mismo
  // lugar tiene un zoom menos en vmap.
  static const double _zoomOffset = 1;

  static const String _terrainSourceId = 'terrain-dem';

  // Elevación gratuita del bucket público de AWS (formato Terrarium).
  static const Map<String, Object?> _terrainSource = {
    'type': 'raster-dem',
    'tiles': [
      'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png',
    ],
    'encoding': 'terrarium',
    'tileSize': 256,
    'maxzoom': 15,
    'attribution': 'Terrain: Mapzen / AWS Terrain Tiles',
  };

  // Capas de la ruta. Los bordes van antes que las líneas para que la unión
  // entre la ruta y el último tramo no deje costuras.
  // Se guardan mientras no cambien los colores (la paleta elegida).
  RouteColors? _layerColors;
  List<Map<String, Object?>> _layers = const [];

  List<Map<String, Object?>> _routeLayers(RouteColors colors) {
    if (!identical(_layerColors, colors)) {
      _layerColors = colors;
      _layers = [
        _lineLayer('route-casing', 'route', colors.casing, 9),
        _lineLayer('route-live-casing', 'route-live', colors.casing, 9),
        _lineLayer('route-line', 'route', colors.line, 5),
        _lineLayer('route-live-line', 'route-live', colors.line, 5),
      ];
    }
    return _layers;
  }

  static Map<String, Object?> _lineLayer(
    String id,
    String source,
    Color color,
    double width,
  ) => {
    'id': id,
    'type': 'line',
    'source': source,
    'layout': const {'line-cap': 'round', 'line-join': 'round'},
    'paint': {'line-color': map3DHexColor(color), 'line-width': width},
  };

  final Map3DRouteCache<Map<String, Object?>> _routeGeoJson =
      Map3DRouteCache<Map<String, Object?>>();

  // Un solo objeto de estilo: vmap compara los estilos por contenido y así la
  // comparación de cada reconstrucción es inmediata.
  late final VmapStyle _style = config.satellite
      ? VmapStyle.json(map3DSatelliteStyleDocument())
      : const VmapStyle.url(map3DStyleUrl);

  bool _readyReported = false;

  void _reportReady() {
    if (_readyReported) return;
    _readyReported = true;
    config.events.onReady();
  }

  void _onError(VmapError error) {
    switch (error.kind) {
      case VmapErrorKind.style:
        debugPrint('vmap: $error');
        config.events.onFailed('No se pudo cargar el estilo del mapa 3D.');
      case VmapErrorKind.gpu:
        // vmap sigue dibujando con el lienzo: no es motivo para salir del 3D.
        debugPrint('vmap: sin GPU, dibuja con el lienzo ($error)');
      case VmapErrorKind.tiles:
      case VmapErrorKind.sprite:
      case VmapErrorKind.fonts:
        debugPrint('vmap: $error');
        config.events.onResourceError?.call();
    }
  }

  VmapOverlay _overlay(Map3DScene scene, RouteColors colors) => VmapOverlay(
    sources: {
      'route': {
        'type': 'geojson',
        'data': _routeGeoJson.resolve(scene.route, map3DLineGeoJson),
      },
      'route-live': {
        'type': 'geojson',
        'data': map3DLineGeoJson(scene.liveSegment),
      },
      if (config.terrain) _terrainSourceId: _terrainSource,
    },
    layers: _routeLayers(colors),
    terrain: config.terrain
        ? const {'source': _terrainSourceId, 'exaggeration': 1.0}
        : null,
  );

  List<VmapMarker> _markers(Map3DScene scene, RouteColors colors) => [
    if (scene.start != null)
      VmapMarker(
        point: scene.start!,
        width: 30,
        height: 30,
        child: RouteMarker(kind: RouteMarkerKind.start, colors: colors),
      ),
    if (scene.end != null)
      VmapMarker(
        point: scene.end!,
        width: 30,
        height: 30,
        child: RouteMarker(kind: RouteMarkerKind.end, colors: colors),
      ),
    if (scene.user != null)
      VmapMarker(
        point: scene.user!,
        width: 22,
        height: 22,
        child: const UserLocationDot(),
      ),
  ];

  @override
  Widget build(BuildContext context, Map3DScene scene) {
    final colors = routeColorsOf(context, darkMap: config.satellite);
    return Stack(
      fit: StackFit.expand,
      children: [
        Vmap(
          controller: _controller,
          style: _style,
          overlay: _overlay(scene, colors),
          markers: _markers(scene, colors),
          maxPitch: 60,
          gestures: config.interactive
              ? const VmapGestureOptions()
              : VmapGestureOptions.none,
          network: const VmapNetworkOptions(userAgent: map3DUserAgent),
          // El crédito (obligatorio) lo dibuja _VmapAttribution, que puede
          // subirse para que no lo tape el panel de la pantalla.
          attribution: false,
          onStyleLoaded: _reportReady,
          onIdle: _reportReady,
          onError: _onError,
          semanticLabel: 'Mapa 3D',
        ),
        _VmapAttribution(
          engine: _controller.engine,
          bottomPadding: scene.attributionBottomPadding,
        ),
      ],
    );
  }

  @override
  void jumpTo(LatLng point, {double? zoom}) {
    // Se asigna la cámara completa (no una animación): cada paso son unos
    // cuantos píxeles y una animación arrastraría la velocidad del paso
    // anterior.
    _controller.camera = _controller.camera.copyWith(
      center: point,
      zoom: zoom == null ? null : zoom - _zoomOffset,
    );
  }

  @override
  Future<void> flyTo(LatLng point, {double? zoom}) {
    return _controller.easeTo(
      _controller.camera.copyWith(
        center: point,
        zoom: zoom == null ? null : zoom - _zoomOffset,
      ),
      duration: const Duration(milliseconds: 600),
    );
  }

  @override
  void fitPoints(List<LatLng> points) {
    if (points.isEmpty) return;
    if (points.length == 1) {
      jumpTo(points.first, zoom: 16);
      return;
    }

    // fitBounds mira de frente; con la cámara inclinada la ruta se sale por
    // arriba, por eso se vuelve a inclinar y se aleja medio nivel.
    final fitted = _controller.cameraFor(
      VmapBounds.around(points),
      padding: const EdgeInsets.all(48),
      maxZoom: 16,
    );
    _controller.camera = fitted.copyWith(
      pitch: config.pitch,
      zoom: fitted.zoom - 0.5,
    );
  }

  @override
  void refreshScene() => _routeGeoJson.reset();

  @override
  void dispose() => _controller.dispose();
}

/// El crédito que piden las fuentes del estilo, abajo a la derecha, como un
/// botón "i" (ver Map3DAttribution): oculto hasta que se toca. Los textos se
/// leen de `VmapEngine.attributions`, como indica el paquete (el mismo texto
/// que dibujaría vmap con `attribution: true`), y se puede subir
/// [bottomPadding] para que no lo tape el panel de la pantalla.
class _VmapAttribution extends StatelessWidget {
  const _VmapAttribution({required this.engine, required this.bottomPadding});

  /// null hasta que el mapa se construye (después de la primera carga).
  final VmapEngine? engine;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final engine = this.engine;
    if (engine == null) return const SizedBox.shrink();

    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        // Solo el botón y el recuadro del texto reciben toques; el resto del
        // mapa sigue recibiendo gestos.
        return Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: EdgeInsets.fromLTRB(4, 4, 4, 4 + bottomPadding),
            child: Map3DAttribution(attributions: engine.attributions),
          ),
        );
      },
    );
  }
}
