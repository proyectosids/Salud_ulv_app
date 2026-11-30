// MARCADORES DE LA RUTA (archivo nuevo)
//
// Los comparten el mapa 2D (map.dart) y los dos motores 3D (map_3d_*.dart): así
// el inicio, el final y la ubicación se ven igual en todos.

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';

/// El azul del marcador de ubicación del plugin del mapa 2D.
const Color mapUserLocationColor = Colors.blue;

/// Colores de la ruta de la paleta elegida para un fondo claro u oscuro. Sin el
/// tema de la app (pruebas) usa los de la paleta original.
RouteColors routeColorsOf(BuildContext context, {required bool darkMap}) {
  final palette =
      Theme.of(context).extension<AppColors>()?.route ?? RoutePalette.original;
  return darkMap ? palette.onDarkMap : palette.onLightMap;
}

enum RouteMarkerKind { start, end }

/// Círculo de inicio (símbolo de "play") o de final (bandera de meta). El
/// centro del círculo es el punto de la ruta.
class RouteMarker extends StatelessWidget {
  const RouteMarker({super.key, required this.kind, required this.colors});

  final RouteMarkerKind kind;
  final RouteColors colors;

  @override
  Widget build(BuildContext context) {
    final isStart = kind == RouteMarkerKind.start;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest.shortestSide;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: isStart ? colors.start : colors.end,
            shape: BoxShape.circle,
            border: Border.all(color: colors.casing, width: size * 0.1),
            boxShadow: const [
              BoxShadow(
                color: Colors.black38,
                blurRadius: 5,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Icon(
              isStart ? Icons.play_arrow_rounded : Icons.sports_score_rounded,
              size: size * 0.62,
              color: colors.onMarker,
              semanticLabel: isStart ? 'Inicio' : 'Final',
            ),
          ),
        );
      },
    );
  }
}

/// Punto azul con borde blanco: la ubicación real de la persona en los mapas 3D
/// (el mismo aspecto que el marcador del mapa 2D).
class UserLocationDot extends StatelessWidget {
  const UserLocationDot({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: mapUserLocationColor,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 5, offset: Offset(0, 1)),
        ],
      ),
    );
  }
}
