import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart';

// UC-203 · MAPA DE RUTA EN TARJETA (archivo nuevo)
//
// Reutiliza MapWidget (no se modifica) con el mismo proveedor de tiles.
//
// Dentro de una pantalla con scroll, un mapa interactivo captura los
// arrastres y el usuario no puede desplazarse. Por eso en la tarjeta el mapa
// es de solo lectura, ajustado para mostrar toda la ruta; al tocarlo se abre
// [FullScreenRouteMapPage], interactivo y con selector de estilo.

/// Ajusta la cámara para mostrar toda la ruta (misma lógica que MapWidget).
void _fitRoute(MapController controller, List<LatLng> points) {
  if (points.isEmpty) return;
  if (points.length == 1) {
    controller.move(points.first, 16);
    return;
  }
  controller.fitCamera(
    CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(points),
      padding: const EdgeInsets.all(32),
      maxZoom: 17,
    ),
  );
}

class RouteMapCard extends StatefulWidget {
  const RouteMapCard({super.key, required this.points, this.height = 220});

  final List<LatLng> points;
  final double height;

  @override
  State<RouteMapCard> createState() => _RouteMapCardState();
}

class _RouteMapCardState extends State<RouteMapCard> {
  final MapController _controller = MapController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openFullScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullScreenRouteMapPage(points: widget.points),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final radius = BorderRadius.circular(spacing.radiusLg);

    if (widget.points.isEmpty) {
      return Container(
        height: widget.height,
        width: double.infinity,
        alignment: Alignment.center,
        padding: EdgeInsets.all(spacing.md),
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: colors.border),
        ),
        child: CustomTextWidget(
          label: 'Esta actividad no contiene puntos GPS válidos',
          fontSize: context.fontsSize.body,
          textAlign: TextAlign.center,
        ),
      );
    }

    return Semantics(
      button: true,
      label: 'Ruta recorrida. Toca para ver el mapa completo',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: radius,
        child: SizedBox(
          height: widget.height,
          child: Stack(
            children: [
              Positioned.fill(
                child: MapWidget(
                  mapController: _controller,
                  startPoint: widget.points.first,
                  endPoint: widget.points.last,
                  routePoints: widget.points,
                  interactive: false,
                  showCurrentLocation: false,
                  mapReady: () =>
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) _fitRoute(_controller, widget.points);
                      }),
                ),
              ),
              // Captura el toque para abrir el mapa completo.
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(onTap: _openFullScreen),
                ),
              ),
              Positioned(
                right: spacing.sm,
                top: spacing.sm,
                child: IgnorePointer(
                  child: Container(
                    padding: EdgeInsets.all(spacing.sm),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.border),
                    ),
                    child: Icon(
                      Icons.open_in_full_rounded,
                      size: context.iconSize.sm,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mapa de la ruta a pantalla completa: interactivo y con selector de estilo
/// (normal, satélite, híbrido, oscuro, minimalista).
class FullScreenRouteMapPage extends StatefulWidget {
  const FullScreenRouteMapPage({super.key, required this.points});

  final List<LatLng> points;

  @override
  State<FullScreenRouteMapPage> createState() => _FullScreenRouteMapPageState();
}

class _FullScreenRouteMapPageState extends State<FullScreenRouteMapPage> {
  final MapController _controller = MapController();
  MapStyle _style = MapStyle.normal;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;

    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        elevation: 0,
        title: CustomTextWidget(
          label: 'Ruta recorrida',
          fontWeight: FontWeight.w700,
          fontSize: context.fontsSize.headline,
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: MapWidget(
              mapController: _controller,
              startPoint: widget.points.first,
              endPoint: widget.points.last,
              routePoints: widget.points,
              mapStyle: _style,
              showCurrentLocation: false,
              mapReady: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _fitRoute(_controller, widget.points);
              }),
            ),
          ),
          Positioned(
            right: spacing.md,
            top: spacing.md,
            child: MapStyleButton(
              selectedStyle: _style,
              onStyleChanged: (style) => setState(() => _style = style),
            ),
          ),
        ],
      ),
    );
  }
}
