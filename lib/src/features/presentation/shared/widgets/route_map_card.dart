import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/map_preference_helpers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d.dart';

// UC-203 · MAPA DE RUTA EN TARJETA (archivo nuevo)
//
// Reutiliza MapWidget (no se modifica) con el mismo proveedor de tiles.
//
// CAMBIO (mapas 3D): el mapa a pantalla completa (FullScreenRouteMapPage) ahora
// también ofrece "3D · Vmap" y "3D · MapLibre" en su listado de estilos. Con uno
// de ellos la ruta se dibuja con Map3DWidget (encuadrada y con la cámara
// inclinada); si el motor 3D no puede cargar, vuelve sola al mapa normal. La
// tarjeta (RouteMapCard) sigue siendo un mapa plano de solo lectura.
//
// CAMBIO (mapa predeterminado): el mapa a pantalla completa abre con el estilo
// que la persona eligió en Perfil > Mapa (MapPreferenceBloc) y con el botón de
// estilos puede cambiarlo solo por esa vez. La tarjeta (RouteMapCard) no lo
// sigue: es una miniatura plana y no se dibujan mapas 3D en listas.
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
  void initState() {
    super.initState();
    // Mapa predeterminado (Perfil > Mapa): la ruta abre con el mapa que la
    // persona eligió; con el botón de estilos puede cambiarlo solo por ahora.
    _style = preferredMapStyle(context);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // El motor 3D no pudo cargar el mapa (sin conexión, servidor caído...): se
  // vuelve al mapa normal, que además tiene caché de teselas, y se avisa.
  void _onMap3DUnavailable(String reason) {
    if (!mounted || !_style.is3D) return;
    // El mapa plano que corresponde: satélite si el 3D era satelital.
    final failed = _style;
    setState(() => _style = _style.flatFallback);
    showMap3DUnavailableMessage(
      context,
      reason,
      onRetry: () {
        if (mounted) setState(() => _style = failed);
      },
    );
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
            child: _style.is3D
                ? Map3DWidget(
                    // La llave por estilo crea un mapa nuevo al cambiar de
                    // motor.
                    key: ValueKey(_style),
                    style: _style,
                    startPoint: widget.points.first,
                    endPoint: widget.points.last,
                    routePoints: widget.points,
                    showCurrentLocation: false,
                    fitRouteOnReady: true,
                    onUnavailable: _onMap3DUnavailable,
                  )
                : MapWidget(
                    mapController: _controller,
                    startPoint: widget.points.first,
                    endPoint: widget.points.last,
                    routePoints: widget.points,
                    mapStyle: _style,
                    showCurrentLocation: false,
                    mapReady: () =>
                        WidgetsBinding.instance.addPostFrameCallback((_) {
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
