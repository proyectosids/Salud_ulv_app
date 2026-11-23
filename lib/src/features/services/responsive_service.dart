import 'package:flutter/material.dart';

/// Tamaños de ventana (mismos cortes que usa Material 3, por ancho).
enum ScreenSize { compact, medium, expanded }

extension ResponsiveContext on BuildContext {
  bool get isLandscape =>
      MediaQuery.orientationOf(this) == Orientation.landscape;

  bool get isPortrait => !isLandscape;

  /// Clasificación según el ANCHO de la pantalla:
  /// compact < 600 · medium 600-839 · expanded >= 840
  ScreenSize get screenSize {
    final width = MediaQuery.sizeOf(this).width;
    if (width >= 840) return ScreenSize.expanded;
    if (width >= 600) return ScreenSize.medium;
    return ScreenSize.compact;
  }

  /// Tablet = el lado corto mide 600 o más (un teléfono en horizontal
  /// NO cuenta como tablet, aunque su ancho sea grande).
  bool get isTablet => MediaQuery.sizeOf(this).shortestSide >= 600;
}

/// Elige qué construir según el ancho DISPONIBLE (no el de toda la pantalla).
/// Si no pasas `medium` usa `compact`; si no pasas `expanded` usa `medium`.
class ResponsiveBuilder extends StatelessWidget {
  const ResponsiveBuilder({
    super.key,
    required this.compact,
    this.medium,
    this.expanded,
  });

  final WidgetBuilder compact;
  final WidgetBuilder? medium;
  final WidgetBuilder? expanded;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final mediumBuilder = medium ?? compact;
        final expandedBuilder = expanded ?? mediumBuilder;

        if (width >= 840) return expandedBuilder(context);
        if (width >= 600) return mediumBuilder(context);
        return compact(context);
      },
    );
  }
}

/// Centra el contenido y limita su ancho máximo, para que en tablets o en
/// horizontal no se estire de lado a lado.
class MaxWidthBox extends StatelessWidget {
  const MaxWidthBox({super.key, required this.child, this.maxWidth = 720});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Ejemplos de uso
// ---------------------------------------------------------------------------
//
// 1) Vertical = columna, horizontal = dos columnas lado a lado:
//
//   context.isLandscape
//       ? Row(children: [Expanded(child: izquierda), Expanded(child: derecha)])
//       : Column(children: [izquierda, derecha])
//
// 2) Distinto diseño según el espacio disponible:
//
//   ResponsiveBuilder(
//     compact: (context) => ListView(children: tarjetas),
//     expanded: (context) => GridView.count(crossAxisCount: 3, children: tarjetas),
//   )
//
// 3) Cuadrícula que ajusta sola el número de columnas:
//
//   GridView(
//     gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
//       maxCrossAxisExtent: 200, // cada tarjeta mide como máximo 200
//       mainAxisSpacing: 12,
//       crossAxisSpacing: 12,
//     ),
//     children: tarjetas,
//   )
//
// 4) Que el contenido no se estire en pantallas anchas:
//
//   SafeArea(child: MaxWidthBox(child: tuContenido))

// ---------------------------------------------------------------------------
// Responsividad global: úsalo UNA vez en MaterialApp
// ---------------------------------------------------------------------------
//
//   MaterialApp(
//     builder: responsiveAppBuilder,
//     ...
//   )
//
// La app ocupa SIEMPRE toda la pantalla (sin franjas a los lados).
// Solo escala el texto según el tipo de dispositivo.

Widget responsiveAppBuilder(BuildContext context, Widget? child) {
  final mediaQuery = MediaQuery.of(context);

  // Se usa el lado CORTO para saber el tipo de dispositivo: así un teléfono
  // en horizontal no recibe el texto agrandado de una tablet.
  final shortest = mediaQuery.size.shortestSide;
  final textScale = shortest >= 840
      ? 1.2
      : shortest >= 600
      ? 1.1
      : 1.0;

  return MediaQuery(
    data: mediaQuery.copyWith(textScaler: TextScaler.linear(textScale)),
    child: child ?? const SizedBox.shrink(),
  );
}

// ---------------------------------------------------------------------------
// Cuadrícula adaptable (estilo web)
// ---------------------------------------------------------------------------

/// Acomoda los hijos en columnas según el ancho disponible:
/// teléfono vertical = 1 columna, tablet o horizontal = 2, 3, 4...
/// Cada columna mide al menos [minItemWidth]; los hijos se estiran para
/// llenar todo el ancho, sin dejar huecos a los lados.
///
/// No hace scroll por sí misma: ponla dentro de un ListView o
/// SingleChildScrollView.
class AdaptiveGrid extends StatelessWidget {
  const AdaptiveGrid({
    super.key,
    required this.children,
    this.minItemWidth = 320,
    this.spacing = 16,
  });

  final List<Widget> children;
  final double minItemWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final rawColumns = ((width + spacing) / (minItemWidth + spacing))
            .floor();
        final columns = rawColumns < 1 ? 1 : rawColumns;
        final itemWidth = (width - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}

// Ejemplo:
//
//   ListView(
//     padding: const EdgeInsets.all(16),
//     children: [
//       AdaptiveGrid(
//         minItemWidth: 300,
//         children: [tarjetaPasos, tarjetaSueno, graficaRitmo, tarjetaIMC],
//       ),
//     ],
//   )
