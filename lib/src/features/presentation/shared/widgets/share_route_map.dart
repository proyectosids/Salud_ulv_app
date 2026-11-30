// MAPA DE FONDO DE LA IMAGEN PARA COMPARTIR (archivo nuevo)
//
// El mapa de la app (MapWidget) sin gestos ni botones, encuadrado en la ruta y
// dejando libres los logos, el botón de tipo de mapa y el texto de la imagen.
// Avisa cuando todas las teselas cargaron (antes, la imagen saldría con huecos)
// o cuando alguna falló.
//
// Para otro estilo u otro intento se crea de nuevo (con otra key).

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart';

class ShareRouteMap extends StatefulWidget {
  const ShareRouteMap({
    super.key,
    required this.route,
    required this.style,
    required this.onLoaded,
    required this.onError,
  });

  /// Espacio libre alrededor de la ruta, en las medidas de la imagen
  /// (360 × 640): arriba los logos, a la derecha el botón y abajo el texto.
  static const EdgeInsets routePadding = EdgeInsets.fromLTRB(45, 140, 90, 260);

  final List<LatLng> route;
  final MapStyle style;
  final VoidCallback onLoaded;
  final VoidCallback onError;

  @override
  State<ShareRouteMap> createState() => _ShareRouteMapState();
}

class _ShareRouteMapState extends State<ShareRouteMap> {
  final MapController _controller = MapController();
  final Set<TileImage> _tiles = Set<TileImage>.identity();
  bool _reported = false;
  bool _checkScheduled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // flutter_map vuelve a llamar aquí cada vez que cambia una tesela.
  Widget _watchTile(BuildContext context, Widget child, TileImage tile) {
    _tiles.add(tile);
    if (!_reported && !_checkScheduled) {
      _checkScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    }
    return child;
  }

  void _check() {
    _checkScheduled = false;
    if (!mounted || _reported) return;
    // Las descartadas por el mapa ya no cuentan.
    _tiles.removeWhere((tile) => tile.cancelLoading.isCompleted);

    if (_tiles.any((tile) => tile.loadError)) {
      _reported = true;
      widget.onError();
    } else if (_tiles.isNotEmpty &&
        _tiles.every((tile) => tile.readyToDisplay)) {
      _reported = true;
      widget.onLoaded();
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: MapWidget(
        mapController: _controller,
        mapStyle: widget.style,
        routePoints: widget.route,
        startPoint: widget.route.first,
        endPoint: widget.route.last,
        pointSize: 30,
        initialCameraFit: CameraFit.coordinates(
          coordinates: widget.route,
          padding: ShareRouteMap.routePadding,
          maxZoom: 17,
        ),
        interactive: false,
        showCurrentLocation: false,
        showAttribution: false,
        silenceTileErrors: false,
        tileBuilder: _watchTile,
      ),
    );
  }
}
