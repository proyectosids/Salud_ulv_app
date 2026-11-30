// Pruebas del mapa 3D (map_3d*.dart) y de su lugar en el listado de estilos.
//
// No dibujan un mapa real (vmap y maplibre necesitan GPU/red): usan un motor
// falso que registra lo que Map3DWidget le pide. Así se prueba lo importante
// de la integración: ubicación real, seguimiento de la cámara, avisos de error
// y el controlador.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map_location_marker/flutter_map_location_marker.dart'
    show LocationMarkerPosition;
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_backend.dart';

class _FakeBackend implements Map3DBackend {
  _FakeBackend(this.config);

  final Map3DBackendConfig config;
  final List<LatLng> jumps = [];
  final List<(LatLng, double?)> flights = [];
  final List<List<LatLng>> fits = [];
  Map3DScene? lastScene;
  bool disposed = false;
  int refreshes = 0;

  @override
  void refreshScene() => refreshes++;

  @override
  Widget build(BuildContext context, Map3DScene scene) {
    lastScene = scene;
    return const SizedBox.expand();
  }

  @override
  void jumpTo(LatLng point, {double? zoom}) => jumps.add(point);

  @override
  Future<void> flyTo(LatLng point, {double? zoom}) async =>
      flights.add((point, zoom));

  @override
  void fitPoints(List<LatLng> points) => fits.add(points);

  @override
  void dispose() => disposed = true;
}

LocationMarkerPosition _position(double lat, double lon) =>
    LocationMarkerPosition(latitude: lat, longitude: lon, accuracy: 0);

void main() {
  group('estilos 3D en el listado de mapas', () {
    test('solo los estilos de vmap y maplibre son 3D', () {
      for (final style in MapStyle.values) {
        final is3D = style.name.startsWith('vmap') ||
            style.name.startsWith('maplibre');
        expect(style.is3D, is3D, reason: '$style');
      }
    });

    test('cada estilo 3D tiene su motor; el relieve es de vmap', () {
      for (final style in MapStyle.values.where((style) => style.is3D)) {
        expect(
          map3DEngineFor(style),
          style.name.startsWith('maplibre')
              ? Map3DEngine.maplibre
              : Map3DEngine.vmap,
          reason: '$style',
        );
      }
    });

    testWidgets('el botón de estilos ofrece las opciones 3D y las entrega',
        (tester) async {
      MapStyle? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: MapStyleButton(
                selectedStyle: MapStyle.normal,
                onStyleChanged: (style) => selected = style,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(MapStyleButton));
      await tester.pumpAndSettle();

      // Los cinco planos de siempre siguen ahí...
      for (final name in [
        'Normal',
        'Satélite',
        'Híbrido',
        'Oscuro',
        'Minimalista',
      ]) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      // ...y los 3D aparecen separados por una línea.
      for (final name in [
        '3D · Vmap',
        '3D · Vmap satélite',
        '3D · Vmap relieve',
        '3D · Vmap relieve satélite',
        '3D · MapLibre',
        '3D · MapLibre satélite',
      ]) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      expect(find.byType(PopupMenuDivider), findsOneWidget);

      await tester.tap(find.text('3D · MapLibre'));
      await tester.pumpAndSettle();
      expect(selected, MapStyle.maplibre3D);
    });
  });

  group('utilidades del mapa 3D', () {
    test('la línea GeoJSON usa [longitud, latitud] y exige dos puntos', () {
      expect(
        map3DLineGeoJson(const [LatLng(10, 20)]),
        {'type': 'FeatureCollection', 'features': <Object?>[]},
      );

      final line = map3DLineGeoJson(const [LatLng(10, 20), LatLng(11, 21)]);
      final geometry = line['geometry'] as Map<String, Object?>;
      expect(geometry['type'], 'LineString');
      expect(geometry['coordinates'], [
        [20.0, 10.0],
        [21.0, 11.0],
      ]);
    });

    test('el color se entrega como #RRGGBB', () {
      expect(map3DHexColor(const Color(0xFF448AFF)), '#448aff');
      expect(map3DHexColor(const Color(0xFFFFFFFF)), '#ffffff');
    });

    test('el caché de ruta solo recalcula cuando la ruta cambia', () {
      final cache = Map3DRouteCache<int>();
      var builds = 0;
      int build(List<LatLng> points) => ++builds;

      final route = <LatLng>[const LatLng(1, 1), const LatLng(2, 2)];
      expect(cache.resolve(route, build), 1);
      expect(cache.resolve(route, build), 1, reason: 'sin cambios');

      route.add(const LatLng(3, 3)); // la ruta crece en el mismo objeto
      expect(cache.resolve(route, build), 2);
      expect(cache.resolve(route, build), 2);
    });
  });

  group('Map3DWidget', () {
    late _FakeBackend backend;
    late StreamController<LocationMarkerPosition?> positions;
    late StreamController<double?> alignRequests;

    setUp(() {
      positions = StreamController<LocationMarkerPosition?>.broadcast();
      alignRequests = StreamController<double?>.broadcast();
    });

    tearDown(() {
      positions.close();
      alignRequests.close();
    });

    Future<void> pumpMap(
      WidgetTester tester, {
      bool following = false,
      bool showCurrentLocation = true,
      bool fitRouteOnReady = false,
      List<LatLng> route = const [],
      Map3DController? controller,
      VoidCallback? onUserInteraction,
      void Function(String)? onUnavailable,
      VoidCallback? onReady,
      MapStyle style = MapStyle.vmap3D,
      Key? key,
      bool watchConnection = true,
      bool reachable = false,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Map3DWidget(
              key: key,
              style: style,
              controller: controller,
              routePoints: route,
              startPoint: route.isEmpty ? null : route.first,
              endPoint: route.isEmpty ? null : route.last,
              showCurrentLocation: showCurrentLocation,
              fitRouteOnReady: fitRouteOnReady,
              positionStream: positions.stream,
              alignRequests: alignRequests.stream,
              following: following,
              onUserInteraction: onUserInteraction,
              onUnavailable: onUnavailable,
              onReady: onReady,
              backendFactory: (config) => backend = _FakeBackend(config),
              watchConnection: watchConnection,
              connectionCheck: () async => reachable,
            ),
          ),
        ),
      );
    }

    testWidgets('empieza en el punto de partida con la inclinación de vivo',
        (tester) async {
      await pumpMap(tester, route: const [LatLng(19.5, -96.9), LatLng(19.6, -96.8)]);

      expect(backend.config.center, const LatLng(19.5, -96.9));
      expect(backend.config.pitch, map3DTrackingPitch);
      expect(backend.config.zoom, map3DDefaultZoom);
      expect(backend.lastScene!.route, hasLength(2));
      expect(backend.lastScene!.start, const LatLng(19.5, -96.9));
      expect(backend.lastScene!.end, const LatLng(19.6, -96.8));
    });

    testWidgets('el relieve y el satélite los decide el estilo elegido', (
      tester,
    ) async {
      var n = 0;
      Future<void> pumpStyle(MapStyle style) =>
          pumpMap(tester, style: style, key: Key('s${n++}'));

      await pumpStyle(MapStyle.vmap3D);
      expect(backend.config.terrain, isFalse);
      expect(backend.config.satellite, isFalse);

      await pumpStyle(MapStyle.vmapTerrain3D);
      expect(backend.config.terrain, isTrue);
      expect(backend.config.satellite, isFalse);

      await pumpStyle(MapStyle.vmapSatellite3D);
      expect(backend.config.terrain, isFalse);
      expect(backend.config.satellite, isTrue);

      await pumpStyle(MapStyle.vmapTerrainSatellite3D);
      expect(backend.config.terrain, isTrue);
      expect(backend.config.satellite, isTrue);

      await pumpStyle(MapStyle.maplibreSatellite3D);
      expect(backend.config.terrain, isFalse);
      expect(backend.config.satellite, isTrue);

      await pumpStyle(MapStyle.maplibre3D);
      expect(backend.config.terrain, isFalse);
      expect(backend.config.satellite, isFalse);
    });

    testWidgets('muestra la ubicación real que llega del seguimiento',
        (tester) async {
      await pumpMap(tester);
      expect(backend.lastScene!.user, isNull);

      positions.add(_position(19.5, -96.9));
      await tester.pump();

      expect(backend.lastScene!.user, const LatLng(19.5, -96.9));
    });

    testWidgets('sin showCurrentLocation no hay punto ni suscripción',
        (tester) async {
      await pumpMap(tester, showCurrentLocation: false, following: true);

      positions.add(_position(19.5, -96.9));
      await tester.pump();

      expect(backend.lastScene!.user, isNull);
      expect(backend.jumps, isEmpty);
    });

    testWidgets('la cámara acompaña a la persona solo si following', (
      tester,
    ) async {
      await pumpMap(tester, following: true);
      positions.add(_position(19.5, -96.9));
      await tester.pump();
      positions.add(_position(19.5001, -96.9001));
      await tester.pump();

      expect(backend.jumps, const [
        LatLng(19.5, -96.9),
        LatLng(19.5001, -96.9001),
      ]);

      // La persona mueve el mapa: following pasa a false y la cámara se queda.
      await pumpMap(tester, following: false);
      positions.add(_position(19.6, -96.8));
      await tester.pump();

      expect(backend.jumps, hasLength(2));
      expect(backend.lastScene!.user, const LatLng(19.6, -96.8));
    });

    testWidgets('una petición de centrar desliza la cámara a la persona',
        (tester) async {
      await pumpMap(tester);

      // Sin ubicación conocida no hay a dónde ir (y no falla).
      alignRequests.add(null);
      await tester.pump();
      expect(backend.flights, isEmpty);

      positions.add(_position(19.5, -96.9));
      await tester.pump();
      alignRequests.add(17.5);
      await tester.pump();

      expect(backend.flights, [(const LatLng(19.5, -96.9), 17.5)]);
    });

    testWidgets('empezar a seguir centra la cámara sin esperar otra ubicación',
        (tester) async {
      await pumpMap(tester);
      positions.add(_position(19.5, -96.9));
      await tester.pump();

      await pumpMap(tester, following: true);

      expect(backend.flights, [(const LatLng(19.5, -96.9), null)]);
    });

    testWidgets('avisa que la persona movió el mapa, sin repetirse de más',
        (tester) async {
      var interactions = 0;
      await pumpMap(tester, onUserInteraction: () => interactions++);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(Map3DWidget)),
      );
      await gesture.moveBy(const Offset(30, 0));
      await gesture.moveBy(const Offset(30, 0));
      await gesture.moveBy(const Offset(30, 0));
      await gesture.up();

      expect(interactions, 1, reason: 'se limita a uno cada 250 ms');
    });

    testWidgets('un toque sin arrastrar no cuenta como mover el mapa', (
      tester,
    ) async {
      var interactions = 0;
      await pumpMap(tester, onUserInteraction: () => interactions++);

      await tester.tap(find.byType(Map3DWidget));

      expect(interactions, 0);
    });

    testWidgets('el cubre de carga se quita cuando el motor está listo y '
        'encuadra la ruta si se pidió', (tester) async {
      var ready = 0;
      await pumpMap(
        tester,
        fitRouteOnReady: true,
        route: const [LatLng(19.5, -96.9), LatLng(19.6, -96.8)],
        onReady: () => ready++,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(backend.config.pitch, map3DRoutePitch);

      backend.config.events.onReady();
      await tester.pump();
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(ready, 1);
      expect(backend.fits.single, hasLength(2));

      // Un segundo aviso no repite nada.
      backend.config.events.onReady();
      await tester.pump();
      await tester.pump();
      expect(ready, 1);
    });

    testWidgets('al cargar el estilo se vuelve a entregar la ruta (la del '
        'progreso es fija y se entrega antes de que cargue)', (tester) async {
      await pumpMap(
        tester,
        fitRouteOnReady: true,
        route: const [LatLng(19.5, -96.9), LatLng(19.6, -96.8)],
      );
      expect(backend.refreshes, 0);

      backend.config.events.onReady();
      await tester.pump();
      await tester.pump();

      expect(backend.refreshes, 1);
      expect(backend.lastScene!.route, hasLength(2)); // sigue entregándola

      backend.config.events.onReady(); // un segundo aviso no repite
      await tester.pump();
      await tester.pump();
      expect(backend.refreshes, 1);
    });

    testWidgets('si el motor falla se avisa una sola vez', (tester) async {
      final reasons = <String>[];
      await pumpMap(tester, onUnavailable: reasons.add);

      backend.config.events.onFailed('sin conexión');
      backend.config.events.onFailed('otra vez');
      await tester.pump();
      await tester.pump();

      expect(reasons, ['sin conexión']);
    });

    Future<List<String>> failResources(
      WidgetTester tester, {
      int times = 2,
      bool watchConnection = true,
      bool reachable = false,
    }) async {
      final reasons = <String>[];
      await pumpMap(
        tester,
        onUnavailable: reasons.add,
        watchConnection: watchConnection,
        reachable: reachable,
      );
      backend.config.events.onReady();
      await tester.pump();
      for (var i = 0; i < times; i++) {
        backend.config.events.onResourceError!();
      }
      await tester.pump();
      await tester.pump();
      return reasons;
    }

    testWidgets('si se pierde la conexión ya cargado se avisa', (tester) async {
      expect(await failResources(tester), [
        'Se perdió la conexión con el mapa 3D.',
      ]);
    });

    testWidgets('un solo fallo suelto no cambia el mapa', (tester) async {
      expect(await failResources(tester, times: 1), isEmpty);
    });

    testWidgets('si el servidor responde se sigue en 3D', (tester) async {
      expect(await failResources(tester, reachable: true), isEmpty);
    });

    testWidgets('con el mapa guardado los fallos no cuentan', (tester) async {
      expect(await failResources(tester, watchConnection: false), isEmpty);
    });

    testWidgets('el aviso ofrece reintentar y se cierra solo', (tester) async {
      var retries = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showMap3DUnavailableMessage(
                  context,
                  'Sin conexión.',
                  onRetry: () => retries++,
                ),
                child: const Text('avisar'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('avisar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(retries, 1);

      await tester.tap(find.text('avisar'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 9));
      await tester.pumpAndSettle();
      expect(find.text('Reintentar'), findsNothing);
    });

    testWidgets('si el estilo tarda demasiado se avisa que no está disponible',
        (tester) async {
      final reasons = <String>[];
      await pumpMap(tester, onUnavailable: reasons.add);

      await tester.pump(map3DLoadTimeout + const Duration(seconds: 1));
      await tester.pump();

      expect(reasons, hasLength(1));
    });

    testWidgets('si carga a tiempo el aviso de tiempo agotado no ocurre',
        (tester) async {
      final reasons = <String>[];
      await pumpMap(tester, onUnavailable: reasons.add);

      backend.config.events.onReady();
      await tester.pump();
      await tester.pump(map3DLoadTimeout + const Duration(seconds: 1));
      await tester.pump();

      expect(reasons, isEmpty);
    });

    testWidgets('el controlador mueve la cámara y no falla sin mapa', (
      tester,
    ) async {
      final controller = Map3DController();

      // Sin mapa montado: no hace nada ni lanza error.
      controller.moveTo(const LatLng(1, 1), zoom: 18);
      controller.fitRoute(const [LatLng(1, 1)]);
      expect(controller.isAttached, isFalse);

      await pumpMap(tester, controller: controller);
      expect(controller.isAttached, isTrue);

      controller.moveTo(const LatLng(19.5, -96.9), zoom: 18);
      controller.fitRoute(const [LatLng(1, 1), LatLng(2, 2)]);
      expect(backend.jumps, const [LatLng(19.5, -96.9)]);
      expect(backend.fits, hasLength(1));

      // Al quitar el mapa el controlador se suelta.
      await tester.pumpWidget(const SizedBox());
      expect(controller.isAttached, isFalse);
      expect(backend.disposed, isTrue);
      controller.moveTo(const LatLng(2, 2));
    });

    testWidgets('al cambiar de estilo se crea un motor nuevo y se suelta el '
        'anterior', (tester) async {
      await pumpMap(tester, key: const ValueKey('a'));
      final first = backend;

      await pumpMap(
        tester,
        key: const ValueKey('b'),
        style: MapStyle.maplibre3D,
      );

      expect(first.disposed, isTrue);
      expect(backend, isNot(same(first)));
      expect(backend.disposed, isFalse);
    });

    testWidgets('el punto del flujo de ubicación se ignora si es el mismo', (
      tester,
    ) async {
      await pumpMap(tester, following: true);

      positions.add(_position(19.5, -96.9));
      positions.add(_position(19.5, -96.9));
      positions.add(null);
      await tester.pump();

      expect(backend.jumps, hasLength(1));
    });
  });
}
