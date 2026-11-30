// Colores de la ruta por paleta, marcadores y ubicación predeterminada.

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  test('cada paleta distingue inicio y final y sus iconos se leen', () {
    for (final palette in AppPalette.values) {
      for (final colors in [
        palette.route.onLightMap,
        palette.route.onDarkMap,
      ]) {
        expect(colors.start, isNot(colors.end), reason: palette.id);
        for (final fill in [colors.start, colors.end]) {
          expect(
            _contrast(fill, colors.onMarker),
            greaterThanOrEqualTo(3),
            reason: '${palette.id} $fill',
          );
        }
      }
      expect(palette.light.route, same(palette.route));
      expect(palette.dark.route, same(palette.route));
    }
  });

  test('solo los mapas oscuros y satelitales usan los tonos claros', () {
    expect(
      MapStyle.values.where(isDarkMap),
      unorderedEquals([
        MapStyle.satellite,
        MapStyle.hybrid,
        MapStyle.dark,
        MapStyle.vmapSatellite3D,
        MapStyle.vmapTerrainSatellite3D,
        MapStyle.maplibreSatellite3D,
      ]),
    );
  });

  Future<MapController> pumpMap(
    WidgetTester tester, {
    AppPalette palette = AppPalette.violet,
    List<LatLng> route = const [],
  }) async {
    final controller = MapController();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [palette.light]),
        home: MapWidget(
          mapController: controller,
          routePoints: route,
          startPoint: route.firstOrNull,
          endPoint: route.lastOrNull,
          showCurrentLocation: false,
          showAttribution: false,
        ),
      ),
    );
    return controller;
  }

  testWidgets('sin ubicación ni ruta abre en la universidad', (tester) async {
    final controller = await pumpMap(tester);

    expect(controller.camera.center, mapDefaultCenter);
    expect(controller.camera.zoom, mapDefaultCenterZoom);
  });

  testWidgets('la ruta y los círculos usan la paleta elegida', (tester) async {
    const route = [LatLng(17.1782, -92.9112), LatLng(17.1790, -92.9100)];
    await pumpMap(tester, route: route);

    final colors = AppPalette.violet.route.onLightMap;
    final layer = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
    expect(layer.polylines.single.color, colors.line);

    expect(find.byType(RouteMarker), findsNWidgets(2));
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(find.byIcon(Icons.sports_score_rounded), findsOneWidget);
  });
}
