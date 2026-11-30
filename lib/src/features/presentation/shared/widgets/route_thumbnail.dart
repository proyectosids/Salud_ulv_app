import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/route_markers.dart';

// UC-204 · MINIATURA DE RUTA (archivo nuevo)
//
// Dibuja solo el trazo de la ruta, sin mapa: en un listado no conviene crear un
// mapa (ni descargar teselas) por tarjeta. Usa el color de ruta de la paleta
// elegida (según el modo claro u oscuro de la app, porque no hay mapa debajo).
//
// CAMBIO (compartir actividad): [color], [strokeWidth] y [decorated] (sombra y
// marcas de inicio y fin) para dibujar el trazo sobre una foto. Sin ellos se ve
// igual que antes.

class RouteThumbnail extends StatelessWidget {
  const RouteThumbnail({
    super.key,
    required this.points,
    this.color,
    this.startColor,
    this.endColor,
    this.strokeWidth = 4,
    this.decorated = false,
  });

  /// null mientras se cargan; con menos de dos puntos no hay trazo.
  final List<LatLng>? points;

  /// Color del trazo; por defecto, el de la ruta de la paleta.
  final Color? color;

  /// Colores de las marcas de inicio y fin (solo con [decorated]); por defecto,
  /// los de la paleta.
  final Color? startColor;
  final Color? endColor;

  final double strokeWidth;

  /// Añade sombra al trazo y marca el inicio y el fin.
  final bool decorated;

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

    final colors = routeColorsOf(
      context,
      darkMap: Theme.of(context).brightness == Brightness.dark,
    );

    return ConstrainedBox(
      constraints: minHeight,
      child: CustomPaint(
        painter: _RoutePainter(
          route,
          color: color ?? colors.line,
          startColor: startColor ?? colors.start,
          endColor: endColor ?? colors.end,
          strokeWidth: strokeWidth,
          decorated: decorated,
        ),
      ),
    );
  }
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(
    this.points, {
    required this.color,
    required this.startColor,
    required this.endColor,
    required this.strokeWidth,
    required this.decorated,
  });

  final List<LatLng> points;
  final Color color;
  final Color startColor;
  final Color endColor;
  final double strokeWidth;
  final bool decorated;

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

    Offset offsetOf(int i) =>
        Offset(dx + (xs[i] - minX) * scale, dy + (ys[i] - minY) * scale);

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final point = offsetOf(i);
      i == 0 ? path.moveTo(point.dx, point.dy) : path.lineTo(point.dx, point.dy);
    }

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (decorated) {
      canvas.drawPath(
        path.shift(const Offset(0, 2)),
        Paint()
          ..color = Colors.black54
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth + 1
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }

    canvas.drawPath(path, stroke);

    if (decorated) {
      // Inicio y fin: cada uno con su color y borde blanco.
      final radius = strokeWidth * 1.2;
      final border = stroke
        ..color = Colors.white
        ..strokeWidth = strokeWidth * 0.6;
      for (final (center, fill) in [
        (offsetOf(0), startColor),
        (offsetOf(points.length - 1), endColor),
      ]) {
        canvas.drawCircle(center, radius, Paint()..color = fill);
        canvas.drawCircle(center, radius, border);
      }
    }
  }

  @override
  bool shouldRepaint(_RoutePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.color != color ||
      oldDelegate.startColor != startColor ||
      oldDelegate.endColor != endColor ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.decorated != decorated;
}
