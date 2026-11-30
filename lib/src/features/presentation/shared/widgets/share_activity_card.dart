// IMAGEN PARA COMPARTIR (archivo nuevo)
//
// Mide siempre 360 × 640 (formato de historia, 9:16) y se exporta a 1080 × 1920,
// así se ve igual en cualquier teléfono. De abajo hacia arriba:
//  1. La foto difuminada y oscurecida, que rellena los huecos.
//  2. La foto completa, sin recortar.
//  3. El mismo degradado de GridActionTile, pero en negro.
//  4. Logos, trazo de la ruta (sin mapa, para no revelar dónde se estuvo),
//     frase motivadora y datos.
// Así es con foto, que es como se abre.
//
// CAMBIO (mapa de fondo): con [map] el mapa sustituye a la foto (capas 1 a 3 y
// el trazo): lleva su propio oscurecido, más ligero para que se vean las calles,
// y el crédito del proveedor en la esquina.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/core/models/activity_summary.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/activity_summary_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/route_markers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/route_thumbnail.dart';

class ShareActivityCard extends StatelessWidget {
  const ShareActivityCard({
    super.key,
    required this.summary,
    required this.background,
    required this.message,
    this.map,
    this.mapCredit,
  });

  static const Size size = Size(360, 640);

  static const String appLogo = 'assets/logos/logoV2.png';
  static const String universityLogo = 'assets/logos/ULV-logo-white.png';

  /// Degradado sobre la foto: las posiciones y opacidades de GridActionTile.
  static const List<int> overlayAlphas = [25, 125, 195];
  static const List<double> overlayStops = [0.4, 0.6, 0.8];

  final ActivitySummary summary;
  final ImageProvider background;
  final String message;

  /// Mapa con la ruta, en lugar de la foto; null = foto con el trazo.
  final Widget? map;

  /// Crédito del proveedor del mapa (obligatorio al mostrarlo).
  final String? mapCredit;

  // La imagen no cambia con el modo claro u oscuro de la app: los textos usan
  // los colores claros. La ruta sí sigue la paleta elegida.
  static final Color _text = AppColors.light.textAlt;
  static const List<Shadow> _textShadow = [
    Shadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 1)),
  ];

  @override
  Widget build(BuildContext context) {
    // El trazo va sobre una foto oscurecida: tonos para fondo oscuro.
    final route = routeColorsOf(context, darkMap: true);
    final baseStyle =
        (Theme.of(context).textTheme.bodyMedium ?? const TextStyle()).copyWith(
          color: _text,
          shadows: _textShadow,
          height: 1.15,
          decoration: TextDecoration.none,
        );

    return SizedBox.fromSize(
      size: size,
      // El tamaño de letra del teléfono no debe descuadrar la imagen.
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
        child: DefaultTextStyle(
          style: baseStyle,
          child: ClipRect(
            child: ColoredBox(
              color: Colors.black,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (map != null) ...[
                    map!,
                    _mapOverlay(),
                  ] else ...[
                    ..._backgroundLayers(),
                    _overlay(),
                  ],
                  Positioned(top: 22, left: 20, right: 20, child: _brand()),
                  if (map == null && summary.route.length >= 2)
                    Positioned(
                      top: 100,
                      left: 40,
                      right: 40,
                      height: 270,
                      child: RouteThumbnail(
                        points: summary.route,
                        color: route.line,
                        startColor: route.start,
                        endColor: route.end,
                        strokeWidth: 6,
                        decorated: true,
                      ),
                    ),
                  Positioned(left: 20, right: 20, bottom: 28, child: _footer()),
                  if (map != null && mapCredit != null)
                    Positioned(
                      right: 10,
                      bottom: 7,
                      child: Text(
                        mapCredit!,
                        style: const TextStyle(fontSize: 8),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _backgroundLayers() {
    Widget photo(BoxFit fit) => Image(
      image: background,
      fit: fit,
      gaplessPlayback: true,
      // Una foto que no se puede leer deja el fondo negro.
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );

    return [
      ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: 24,
          sigmaY: 24,
          tileMode: TileMode.clamp,
        ),
        child: photo(BoxFit.cover),
      ),
      ColoredBox(color: Colors.black.withAlpha(90)),
      photo(BoxFit.contain),
    ];
  }

  Widget _overlay() => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          for (final alpha in overlayAlphas) Colors.black.withAlpha(alpha),
        ],
        stops: overlayStops,
      ),
    ),
  );

  // Sobre el mapa solo se oscurece donde hay logos y texto.
  Widget _mapOverlay() => const IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xB3000000),
            Color(0x00000000),
            Color(0x00000000),
            Color(0xB0000000),
            Color(0xE6000000),
          ],
          stops: [0, 0.2, 0.56, 0.7, 0.86],
        ),
      ),
    ),
  );

  Widget _brand() => Row(
    children: [
      Container(
        width: 46,
        height: 46,
        padding: const EdgeInsets.all(5),
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Colors.black38, blurRadius: 8)],
        ),
        child: Image.asset(appLogo),
      ),
      const SizedBox(width: 10),
      const Text(
        'Salud ULV',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      const Spacer(),
      // El logo es blanco: una copia oscura detrás lo separa de cielos claros.
      SizedBox(
        height: 52,
        child: Stack(
          children: [
            Transform.translate(
              offset: const Offset(0, 1),
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                child: Image.asset(universityLogo, color: Colors.black54),
              ),
            ),
            Image.asset(universityLogo),
          ],
        ),
      ),
    ],
  );

  Widget _footer() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        message,
        textAlign: TextAlign.center,
        maxLines: 3,
        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      Text(
        formatActivityTitle(summary),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12),
      ),
      const SizedBox(height: 14),
      Divider(height: 1, color: _text.withValues(alpha: 0.35)),
      const SizedBox(height: 12),
      Row(
        children: [
          for (final stat in shareStats(summary))
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    stat.label,
                    style: TextStyle(
                      fontSize: 11,
                      color: _text.withValues(alpha: 0.8),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      stat.value,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ],
  );
}
