// ============================================================
// MAPA 3D · motor maplibre (archivo nuevo)
// ============================================================
//
// maplibre (paquete `maplibre`, licencia BSD-3) lleva MapLibre Native a
// Flutter por FFI: el mapa lo dibuja el motor nativo de MapLibre (OpenGL ES en
// Android, Metal en iOS) y se muestra en una textura de Flutter, así que los
// widgets de Flutter se pueden poner encima sin problemas.
//
// Notas de este motor:
//  • Las capas son declarativas: la ruta y el último tramo en vivo se pasan
//    como capas del mapa; cuando cambian, el paquete actualiza solo lo que
//    cambió.
//  • Los puntos (inicio, fin, ubicación real) son widgets en una WidgetLayer,
//    para que lleven icono como en los otros mapas.
//  • Algunas clases de este paquete se llaman igual que las de flutter_map o
//    que el MapStyle de la app (MapController, MapStyle, Marker...), por eso se
//    importa con el prefijo `ml`.
//  • Solo un fallo al cargar el estilo se avisa como "mapa no disponible"; los
//    de teselas o glifos sueltos (mala señal) los reintenta el motor.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:maplibre/maplibre.dart' as ml;
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_attribution.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_backend.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_satellite_style.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/route_markers.dart';

class MapLibreBackend implements Map3DBackend {
  MapLibreBackend(this.config);

  final Map3DBackendConfig config;

  ml.MapController? _controller;
  bool _disposed = false;
  bool _readyReported = false;

  final Map3DRouteCache<List<ml.Feature<ml.LineString>>> _routeFeatures =
      Map3DRouteCache<List<ml.Feature<ml.LineString>>>();

  ml.Geographic _geographic(LatLng point) =>
      ml.Geographic(lon: point.longitude, lat: point.latitude);

  ml.Feature<ml.LineString> _line(List<LatLng> points) =>
      ml.Feature<ml.LineString>(
        geometry: ml.LineString.from(points.map(_geographic)),
      );

  late final ml.MapOptions _options = ml.MapOptions(
    // Con "satélite": el estilo de map_3d_satellite_style.dart (imágenes de
    // satélite + edificios en 3D + nombres); si no, el mapa vectorial.
    style: config.satellite
        ? ml.MapStyle.json(map3DSatelliteStyleJson)
        : const ml.MapStyle.url(map3DStyleUrl),
    initCamera: ml.CameraUpdate.position(
      center: _geographic(config.center),
      zoom: config.zoom,
      pitch: config.pitch,
    ),
    maxPitch: 60,
    gestures: config.interactive
        ? const ml.MapGestures()
        : const ml.MapGestures.none(),
    movements: config.interactive
        ? const ml.MapMovements()
        : const ml.MapMovements.none(),
  );

  void _reportReady() {
    if (_readyReported || _disposed) return;
    _readyReported = true;
    config.events.onReady();
  }

  void _onError(ml.MapEventError error) {
    if (_disposed) return;
    debugPrint('maplibre: $error');
    if (error.kind == ml.MapErrorKind.style) {
      config.events.onFailed('No se pudo cargar el estilo del mapa 3D.');
    } else {
      config.events.onResourceError?.call();
    }
  }

  ml.PolylineLayer _polyline(
    String id,
    List<ml.Feature<ml.LineString>> lines,
    Color color,
    double width,
  ) => ml.PolylineLayer(
    id: id,
    polylines: lines,
    color: .literal(color),
    width: .literal(width),
  );

  ml.Marker _marker(LatLng point, double size, Widget child) =>
      ml.Marker(point: _geographic(point), size: Size.square(size), child: child);

  // Inicio, final y ubicación real son widgets sobre el mapa. La ubicación va
  // al final para que nada la tape.
  List<ml.Marker> _markers(Map3DScene scene, RouteColors colors) => [
    if (scene.start != null)
      _marker(
        scene.start!,
        30,
        RouteMarker(kind: RouteMarkerKind.start, colors: colors),
      ),
    if (scene.end != null)
      _marker(
        scene.end!,
        30,
        RouteMarker(kind: RouteMarkerKind.end, colors: colors),
      ),
    if (scene.user != null)
      _marker(scene.user!, 22, const UserLocationDot()),
  ];

  List<ml.Layer> _layers(Map3DScene scene, RouteColors colors) {
    final routeLines = scene.route.length > 1
        ? _routeFeatures.resolve(scene.route, (points) => [_line(points)])
        : const <ml.Feature<ml.LineString>>[];
    final liveLines = scene.liveSegment.length > 1
        ? [_line(scene.liveSegment)]
        : const <ml.Feature<ml.LineString>>[];

    // El orden es el de dibujo: bordes y, encima, líneas.
    return <ml.Layer>[
      _polyline('route-casing', routeLines, colors.casing, 9),
      _polyline('route-live-casing', liveLines, colors.casing, 9),
      _polyline('route-line', routeLines, colors.line, 5),
      _polyline('route-live-line', liveLines, colors.line, 5),
    ];
  }

  // La instancia del mapa se conserva: así Flutter no revisa sus opciones en
  // cada reconstrucción; solo cambian las capas.
  @override
  Widget build(BuildContext context, Map3DScene scene) {
    final colors = routeColorsOf(context, darkMap: config.satellite);
    return ml.MapLibreMap(
      options: _options,
      onMapCreated: (controller) => _controller = controller,
      onStyleLoaded: (_) => _reportReady(),
      onError: _onError,
      layers: _layers(scene, colors),
      children: [
        ml.WidgetLayer(markers: _markers(scene, colors)),
        // El crédito de las fuentes de datos es obligatorio; va como un botón
        // "i" (oculto hasta que se toca) y se sube para que no lo tape el
        // panel de la pantalla.
        _MaplibreAttribution(bottomPadding: scene.attributionBottomPadding),
      ],
    );
  }

  Future<void> _guard(Future<Object?> operation) async {
    try {
      await operation;
    } catch (error) {
      // Un movimiento de cámara fallido nunca debe tumbar la pantalla.
      debugPrint('maplibre: no se pudo mover la cámara ($error)');
    }
  }

  @override
  void jumpTo(LatLng point, {double? zoom}) {
    final controller = _controller;
    if (controller == null || _disposed) return;
    unawaited(
      _guard(
        controller.moveCamera(
          ml.CameraUpdate.position(center: _geographic(point), zoom: zoom),
        ),
      ),
    );
  }

  @override
  Future<void> flyTo(LatLng point, {double? zoom}) async {
    final controller = _controller;
    if (controller == null || _disposed) return;
    await _guard(
      controller.animateCamera(
        ml.CameraUpdate.position(center: _geographic(point), zoom: zoom),
        animation: const ml.CameraAnimation.ease(
          duration: Duration(milliseconds: 600),
        ),
      ),
    );
  }

  @override
  void fitPoints(List<LatLng> points) {
    final controller = _controller;
    if (controller == null || _disposed || points.isEmpty) return;
    if (points.length == 1) {
      jumpTo(points.first, zoom: 16);
      return;
    }
    unawaited(
      _guard(
        controller.moveCamera(
          ml.CameraUpdate.points(
            points.map(_geographic).toList(growable: false),
            padding: const EdgeInsets.all(48),
            pitch: config.pitch,
            maxZoom: 16.5,
          ),
        ),
      ),
    );
  }

  @override
  void refreshScene() => _routeFeatures.reset();

  @override
  void dispose() {
    _disposed = true;
    _controller = null;
  }
}

/// Crédito de las fuentes del estilo para el motor maplibre: el mismo botón "i"
/// que usa vmap (Map3DAttribution), con los créditos que entrega el estilo y el
/// de MapLibre. Reemplaza a `SourceAttribution` del paquete, que empezaba con
/// el texto desplegado.
class _MaplibreAttribution extends StatelessWidget {
  const _MaplibreAttribution({required this.bottomPadding});

  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final style = ml.StyleController.maybeOf(context);
    // Suscribirse a la cámara vuelve a leer los créditos cuando el estilo ya
    // cargó (igual que SourceAttribution del paquete).
    final camera = ml.CameraPosition.maybeOf(context);
    if (style == null || camera == null) return const SizedBox.shrink();

    return ml.MapAlignItem(
      alignment: Alignment.bottomRight,
      padding: EdgeInsets.fromLTRB(10, 10, 10, 10 + bottomPadding),
      child: Map3DAttribution(
        attributions: [
          '<a href="https://pub.dev/packages/maplibre">MapLibre</a>',
          ...style.attributions,
        ],
      ),
    );
  }
}
