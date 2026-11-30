// ============================================================
// MAPA 3D (archivo nuevo)
// ============================================================
//
// Widget del mapa 3D de prueba. Recibe lo mismo que MapWidget (el mapa 2D de
// shared/widgets/map.dart) y dibuja:
//  • la ruta recorrida (borde blanco + línea azul) y el último tramo en vivo,
//  • los marcadores de inicio y fin,
//  • la ubicación real de la persona,
// con la cámara inclinada y los edificios en 3D.
//
// El motor lo decide el estilo elegido en el listado de mapas:
//   MapStyle.vmap3D        → vmap, con edificios en 3D (map_3d_vmap.dart)
//   MapStyle.vmapTerrain3D → vmap, con edificios en 3D y relieve del terreno
//   MapStyle.maplibre3D    → maplibre (map_3d_maplibre.dart)
//   y la versión "satélite" de cada uno (vmapSatellite3D,
//   vmapTerrainSatellite3D, maplibreSatellite3D): los mismos edificios en 3D
//   sobre imágenes de satélite (map_3d_satellite_style.dart).
//
// Qué resuelve este archivo (igual para los dos motores, para que no se
// duplique):
//  • UBICACIÓN REAL: en vivo usa el flujo suave de TrackingMapFollower
//    (positionStream); sin actividad usa el mismo flujo de ubicación que el
//    mapa 2D (CurrentLocationLayer de flutter_map_location_marker), con su
//    misma gestión de permisos.
//  • SEGUIMIENTO: con [following] la cámara acompaña a la persona paso a paso;
//    [alignRequests] la devuelve a su ubicación deslizándose (botón "mi
//    ubicación" y reenfoque a los 5 s). Si la persona mueve el mapa con la
//    mano se avisa con [onUserInteraction] para que el follower suspenda el
//    seguimiento, igual que en el 2D.
//  • CAMBIO SEGURO: si el motor no puede cargar el estilo (sin conexión,
//    servidor caído, más de [map3DLoadTimeout] esperando) se avisa una sola vez
//    con [onUnavailable] y la pantalla vuelve al mapa normal. Cualquier error
//    al mover la cámara se atrapa: no tumba la pantalla.
//  • CONTROLADOR PROPIO ([Map3DController]): la pantalla no puede usar el
//    MapController de flutter_map con este mapa (no hay FlutterMap montado).

import 'dart:async';

import 'package:flutter/foundation.dart'
    show ValueListenable, debugPrint, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter_map_location_marker/flutter_map_location_marker.dart'
    show LocationMarkerDataStreamFactory, LocationMarkerPosition;
import 'package:latlong2/latlong.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/map_error_handling.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart'
    show
        mapDefaultCenter, MapStyle;
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_backend.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_maplibre.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_vmap.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';

export 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_backend.dart'
    show
        Map3DBackend,
        Map3DBackendConfig,
        Map3DBackendFactory,
        Map3DScene,
        map3DDefaultZoom;

enum Map3DEngine { vmap, maplibre }

/// Motor que dibuja un estilo 3D.
Map3DEngine map3DEngineFor(MapStyle style) =>
    style == MapStyle.maplibre3D || style == MapStyle.maplibreSatellite3D
    ? Map3DEngine.maplibre
    : Map3DEngine.vmap;

/// Aviso estándar cuando un motor 3D no está disponible y se vuelve al mapa
/// normal. Con [onRetry] ofrece volver a intentar el 3D.
void showMap3DUnavailableMessage(
  BuildContext context,
  String reason, {
  VoidCallback? onRetry,
}) {
  CustomSnackBar.show(
    context,
    message: '$reason Se volvió al mapa plano.',
    duration: Duration(seconds: onRetry == null ? 4 : 8),
    action: onRetry == null
        ? null
        : SnackBarAction(label: 'Reintentar', onPressed: onRetry),
    // No se queda fijo: taparía los controles de la actividad.
    persist: false,
  );
}

/// Mueve la cámara del [Map3DWidget] desde la pantalla (el equivalente al
/// MapController de flutter_map). Sin un mapa 3D montado no hace nada, así la
/// pantalla puede llamarlo sin comprobar nada.
class Map3DController {
  _Map3DControllerHost? _host;

  bool get isAttached => _host != null;

  /// Centra el mapa en [point]. [zoom] usa la escala de flutter_map (el 18 del
  /// mapa 2D); null conserva el actual.
  void moveTo(LatLng point, {double? zoom}) =>
      _host?.moveCamera(point, zoom: zoom);

  /// Encuadra toda la ruta.
  void fitRoute(List<LatLng> points) => _host?.fitCamera(points);
}

abstract interface class _Map3DControllerHost {
  void moveCamera(LatLng point, {double? zoom});
  void fitCamera(List<LatLng> points);
}

class Map3DWidget extends StatefulWidget {
  const Map3DWidget({
    super.key,
    required this.style,
    this.controller,
    this.initialCenter,
    this.startPoint,
    this.endPoint,
    this.routePoints = const [],
    this.interactive = true,
    this.showCurrentLocation = true,
    this.fitRouteOnReady = false,
    this.initialZoom = map3DDefaultZoom,
    this.initialPitch,
    this.positionStream,
    this.alignRequests,
    this.following = false,
    this.liveSegment,
    this.onUserInteraction,
    this.onReady,
    this.onUnavailable,
    this.attributionBottomPadding = 0,
    this.backendFactory,
    this.watchConnection = true,
    this.connectionCheck,
  });

  /// Estilo del listado de mapas; debe ser uno 3D (`style.is3D`).
  final MapStyle style;

  final Map3DController? controller;

  /// Dónde empieza la cámara. Si es null: el inicio de la ruta o, si tampoco
  /// hay, el centro por defecto del mapa 2D.
  final LatLng? initialCenter;

  final LatLng? startPoint;
  final LatLng? endPoint;
  final List<LatLng> routePoints;

  /// false = vista de solo lectura (sin gestos).
  final bool interactive;

  /// Muestra la ubicación real de la persona (como `showCurrentLocation` del
  /// mapa 2D).
  final bool showCurrentLocation;

  /// Encuadra toda la ruta en cuanto el mapa carga (pantalla de ruta).
  final bool fitRouteOnReady;

  /// Escala de flutter_map.
  final double initialZoom;

  /// Grados; null = 55 en vivo y 45 al ver una ruta.
  final double? initialPitch;

  /// Posiciones propias para el marcador (el flujo suave del follower). Null
  /// usa la ubicación del dispositivo, como el mapa 2D.
  final Stream<LocationMarkerPosition?>? positionStream;

  /// Peticiones de volver a centrar la cámara en la persona (el valor es el
  /// zoom en escala de flutter_map; null conserva el actual).
  final Stream<double?>? alignRequests;

  /// Si la cámara acompaña a la persona en cada ubicación.
  final bool following;

  /// Último tramo de la ruta que avanza junto al marcador.
  final ValueListenable<List<LatLng>>? liveSegment;

  /// La persona movió el mapa con la mano (se avisa como mucho cada 250 ms).
  final VoidCallback? onUserInteraction;

  /// El mapa cargó y ya se ve.
  final VoidCallback? onReady;

  /// El motor no pudo cargar el mapa. Se llama una sola vez; [reason] es un
  /// texto para mostrar. La pantalla debe volver a un mapa 2D.
  final void Function(String reason)? onUnavailable;

  /// Cuánto se sube el crédito del mapa, para que no lo tape lo que la pantalla
  /// ponga abajo (igual que `attributionBottomPadding` de MapWidget).
  final double attributionBottomPadding;

  /// Solo para pruebas: reemplaza al motor real por uno falso.
  @visibleForTesting
  final Map3DBackendFactory? backendFactory;

  /// false = los fallos de descarga no cuentan (se está usando un mapa
  /// guardado sin conexión).
  final bool watchConnection;

  /// Solo para pruebas: reemplaza la comprobación del servidor de mapas.
  @visibleForTesting
  final Future<bool> Function()? connectionCheck;

  @override
  State<Map3DWidget> createState() => _Map3DWidgetState();
}

class _Map3DWidgetState extends State<Map3DWidget>
    implements _Map3DControllerHost {
  late Map3DBackend _backend;
  StreamSubscription<LocationMarkerPosition?>? _positionSubscription;
  StreamSubscription<double?>? _alignSubscription;
  Timer? _loadTimeout;

  // Pérdida de conexión con el mapa ya cargado: se vuelve al plano.
  late final MapConnectionMonitor _connection = MapConnectionMonitor(
    onLost: () => _fail('Se perdió la conexión con el mapa 3D.'),
    isReachable: widget.connectionCheck,
  );

  LatLng? _user;
  bool _ready = false;
  bool _failureReported = false;

  // Cuántos deslizamientos de cámara hay en curso: mientras dura alguno, los
  // pasos del seguimiento no lo interrumpen.
  int _aligning = 0;

  DateTime _lastInteraction = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    assert(widget.style.is3D, 'Map3DWidget solo dibuja estilos 3D.');
    _backend = _createBackend();
    widget.controller?._host = this;
    widget.liveSegment?.addListener(_onLiveSegmentChanged);
    _subscribePositions();
    _subscribeAlignRequests();
    _startLoadTimeout();
  }

  // ───────── motor ─────────

  Map3DBackend _createBackend() {
    final config = Map3DBackendConfig(
      center:
          _user ??
          widget.initialCenter ??
          widget.startPoint ??
          (widget.routePoints.isNotEmpty
              ? widget.routePoints.first
              : mapDefaultCenter),
      zoom: widget.initialZoom,
      pitch:
          widget.initialPitch ??
          (widget.fitRouteOnReady ? map3DRoutePitch : map3DTrackingPitch),
      interactive: widget.interactive,
      // El relieve y las imágenes de satélite los decide el estilo elegido.
      terrain: widget.style.hasTerrain,
      satellite: widget.style.isSatellite3D,
      events: Map3DBackendEvents(
        onReady: _onBackendReady,
        onFailed: _fail,
        onResourceError: _onResourceError,
      ),
    );

    final factory = widget.backendFactory;
    if (factory != null) return factory(config);

    return switch (map3DEngineFor(widget.style)) {
      Map3DEngine.vmap => VmapBackend(config),
      Map3DEngine.maplibre => MapLibreBackend(config),
    };
  }

  void _startLoadTimeout() {
    _loadTimeout?.cancel();
    _loadTimeout = Timer(map3DLoadTimeout, () {
      if (!_ready) _fail('El mapa 3D tardó demasiado en cargar.');
    });
  }

  // Los motores avisan desde sus propios callbacks, que pueden llegar durante
  // una construcción: se difiere al siguiente cuadro.
  void _later(VoidCallback action) {
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      if (mounted) action();
    });
    // addPostFrameCallback no pide un cuadro por sí solo: se pide para que el
    // aviso no espere a que algo más repinte la pantalla.
    binding.ensureVisualUpdate();
  }

  void _onBackendReady() {
    _later(() {
      if (_ready) return;
      // Se vuelve a entregar la ruta ya con el estilo cargado.
      _backend.refreshScene();
      setState(() => _ready = true);
      _loadTimeout?.cancel();
      if (widget.fitRouteOnReady && widget.routePoints.isNotEmpty) {
        _backend.fitPoints(widget.routePoints);
      }
      widget.onReady?.call();
    });
  }

  void _fail(String reason) {
    _later(() {
      if (_failureReported) return;
      _failureReported = true;
      _loadTimeout?.cancel();
      debugPrint('Map3D: no disponible ($reason)');
      widget.onUnavailable?.call(reason);
    });
  }

  void _onResourceError() {
    if (!mounted || !widget.watchConnection) return;
    unawaited(_connection.reportError());
  }

  // ───────── ubicación real ─────────

  Stream<LocationMarkerPosition?> _locationStream() =>
      widget.positionStream ??
      // El mismo flujo (y los mismos permisos) que usa el mapa 2D.
      const LocationMarkerDataStreamFactory().fromGeolocatorPositionStream();

  void _subscribePositions() {
    _positionSubscription?.cancel();
    _positionSubscription = null;
    if (!widget.showCurrentLocation) return;

    _positionSubscription = _locationStream().listen(
      _onPosition,
      // Sin permiso o con el GPS apagado el flujo avisa con un error; el
      // permiso lo gestiona la pantalla, aquí solo no se muestra el punto.
      onError: (Object error) => debugPrint('Map3D: ubicación ($error)'),
    );
  }

  void _onPosition(LocationMarkerPosition? position) {
    if (position == null || !mounted) return;
    final point = LatLng(position.latitude, position.longitude);
    if (point == _user) return;

    setState(() => _user = point);
    if (widget.following && _aligning == 0) _backend.jumpTo(point);
  }

  // ───────── cámara ─────────

  void _subscribeAlignRequests() {
    _alignSubscription?.cancel();
    _alignSubscription = widget.alignRequests?.listen(_alignToUser);
  }

  Future<void> _alignToUser(double? zoom) async {
    final target = _user;
    if (target == null || !mounted) return;

    _aligning++;
    try {
      await _backend.flyTo(target, zoom: zoom);
    } catch (error) {
      debugPrint('Map3D: no se pudo centrar ($error)');
    } finally {
      _aligning--;
    }
  }

  @override
  void moveCamera(LatLng point, {double? zoom}) =>
      _backend.jumpTo(point, zoom: zoom);

  @override
  void fitCamera(List<LatLng> points) => _backend.fitPoints(points);

  // ───────── interacción ─────────

  void _onPointerMove(PointerMoveEvent event) {
    final onInteraction = widget.onUserInteraction;
    if (onInteraction == null || !widget.interactive) return;

    // Mover un dedo genera decenas de eventos por segundo; al follower le
    // basta con enterarse unas pocas veces.
    final now = DateTime.now();
    if (now.difference(_lastInteraction) < const Duration(milliseconds: 250)) {
      return;
    }
    _lastInteraction = now;
    onInteraction();
  }

  void _onLiveSegmentChanged() {
    if (mounted) setState(() {});
  }

  // ───────── ciclo de vida ─────────

  @override
  void didUpdateWidget(Map3DWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller?._host == this) {
        oldWidget.controller?._host = null;
      }
      widget.controller?._host = this;
    }
    if (oldWidget.liveSegment != widget.liveSegment) {
      oldWidget.liveSegment?.removeListener(_onLiveSegmentChanged);
      widget.liveSegment?.addListener(_onLiveSegmentChanged);
    }
    if (oldWidget.positionStream != widget.positionStream ||
        oldWidget.showCurrentLocation != widget.showCurrentLocation) {
      _subscribePositions();
    }
    if (oldWidget.alignRequests != widget.alignRequests) {
      _subscribeAlignRequests();
    }

    // Otro estilo = otro motor (la pantalla además cambia la llave del widget,
    // esto cubre que no lo haga).
    if (oldWidget.style != widget.style) {
      _backend.dispose();
      _ready = false;
      _failureReported = false;
      _backend = _createBackend();
      _startLoadTimeout();
    }

    // El seguimiento acaba de empezar: la cámara se desliza hacia la persona
    // sin esperar a la siguiente ubicación.
    if (!oldWidget.following && widget.following) _alignToUser(null);
  }

  @override
  void dispose() {
    _loadTimeout?.cancel();
    _connection.dispose();
    _positionSubscription?.cancel();
    _alignSubscription?.cancel();
    widget.liveSegment?.removeListener(_onLiveSegmentChanged);
    if (widget.controller?._host == this) widget.controller?._host = null;
    _backend.dispose();
    super.dispose();
  }

  Map3DScene _scene() => Map3DScene(
    route: widget.routePoints,
    liveSegment: widget.liveSegment?.value ?? const [],
    start: widget.startPoint,
    end: widget.endPoint,
    user: widget.showCurrentLocation ? _user : null,
    attributionBottomPadding: widget.attributionBottomPadding,
  );

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Listener no compite en el reconocimiento de gestos: el mapa sigue
        // recibiendo los suyos y aquí solo se entera de que lo tocan.
        Listener(
          behavior: HitTestBehavior.translucent,
          onPointerMove: _onPointerMove,
          child: _backend.build(context, _scene()),
        ),
        if (!_ready)
          Positioned.fill(
            child: IgnorePointer(
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surface,
                child: const Center(child: CircularProgressIndicator()),
              ),
            ),
          ),
      ],
    );
  }
}
