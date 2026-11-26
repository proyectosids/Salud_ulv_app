import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart'
    show mapRouteColor;

// UC-204 · MINIATURA DE RUTA (archivo nuevo)
//
// Dibuja solo el trazo de la ruta, sin mapa: en un listado no conviene crear un
// mapa (ni descargar teselas) por tarjeta. Usa el color de ruta de los mapas.

class RouteThumbnail extends StatelessWidget {
  const RouteThumbnail({super.key, required this.points});

  /// null mientras se cargan; con menos de dos puntos no hay trazo.
  final List<LatLng>? points;

  @override
  Widget build(BuildContext context) {
    final route = points;
    const minHeight = BoxConstraints(minHeight: 112);

    if (route == null || route.length < 2) {
      return ConstrainedBox(
        constraints: minHeight,
        child: Center(
          child: route == null
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  Icons.location_off_outlined,
                  color: context.colors.textSecondary,
                  semanticLabel: 'Sin ruta registrada',
                ),
        ),
      );
    }

    return ConstrainedBox(
      constraints: minHeight,
      child: CustomPaint(painter: _RoutePainter(route)),
    );
  }
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.points);

  final List<LatLng> points;

  @override
  void paint(Canvas canvas, Size size) {
    const padding = 12.0;

    // La longitud se corrige con la latitud para no deformar el trazo.
    final lonScale = math.cos(points.first.latitude * math.pi / 180);
    final xs = [for (final p in points) p.longitude * lonScale];
    final ys = [for (final p in points) -p.latitude];

    final minX = xs.reduce(math.min);
    final minY = ys.reduce(math.min);
    final width = xs.reduce(math.max) - minX;
    final height = ys.reduce(math.max) - minY;
    final available = Size(
      math.max(0, size.width - padding * 2),
      math.max(0, size.height - padding * 2),
    );

    final scale = math.min(
      width == 0 ? double.infinity : available.width / width,
      height == 0 ? double.infinity : available.height / height,
    );
    if (!scale.isFinite) return;

    final dx = (size.width - width * scale) / 2;
    final dy = (size.height - height * scale) / 2;

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = dx + (xs[i] - minX) * scale;
      final y = dy + (ys[i] - minY) * scale;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = mapRouteColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_RoutePainter oldDelegate) => oldDelegate.points != points;
}
