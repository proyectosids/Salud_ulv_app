import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_attribution.dart';

// Crédito de los mapas 3D: solo un botón "i" pequeño; el texto se ve al tocarlo.

const _esri = 'Tiles © Esri';
const _terrain = 'Terrain: Mapzen / AWS Terrain Tiles';
const _openFreeMap =
    '<a href="https://openfreemap.org" target="_blank">OpenFreeMap</a> '
    '<a href="https://www.openmaptiles.org/" target="_blank">&copy; OpenMapTiles</a> '
    'Data from <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>';

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(body: Align(alignment: Alignment.bottomRight, child: child)),
);

void main() {
  group('parseAttributionHtml', () {
    test('texto suelto', () {
      expect(parseAttributionHtml(_esri), [const AttributionSegment(_esri)]);
    });

    test('enlace con su dirección', () {
      expect(
        parseAttributionHtml('<a href="https://maplibre.org/">MapLibre</a>'),
        [
          AttributionSegment('MapLibre', Uri.parse('https://maplibre.org/')),
        ],
      );
    });

    test('mezcla de enlaces y texto, en orden', () {
      final segments = parseAttributionHtml(_openFreeMap);

      expect(segments.map((s) => s.text), [
        'OpenFreeMap',
        '© OpenMapTiles',
        'Data from',
        'OpenStreetMap',
      ]);
      expect(segments.map((s) => s.link != null), [true, true, false, true]);
      expect(
        segments.last.link,
        Uri.parse('https://www.openstreetmap.org/copyright'),
      );
    });

    test('decodifica las entidades HTML', () {
      expect(parseAttributionHtml('&copy; A &amp; B'), [
        const AttributionSegment('© A & B'),
      ]);
    });

    test('solo acepta enlaces http y https', () {
      final segments = parseAttributionHtml(
        '<a href="javascript:alert(1)">malo</a>'
        '<a href="file:///etc/passwd">archivo</a>'
        '<a href="http://ok.example">http</a>',
      );

      expect(segments.map((s) => s.text), ['malo', 'archivo', 'http']);
      expect(segments[0].link, isNull); // se ve el texto, sin enlace
      expect(segments[1].link, isNull);
      expect(segments[2].link, Uri.parse('http://ok.example'));
    });

    test('descarta otras etiquetas y deja su texto', () {
      expect(parseAttributionHtml('<b>Hola</b> <i>mundo</i>'), [
        const AttributionSegment('Hola mundo'),
      ]);
    });

    test('vacío o solo etiquetas no da nada', () {
      expect(parseAttributionHtml(''), isEmpty);
      expect(parseAttributionHtml('<br/>'), isEmpty);
      expect(parseAttributionHtml('<a href="https://x.y"></a>'), isEmpty);
    });

    test('tolera comillas simples y mayúsculas', () {
      final segments = parseAttributionHtml("<A HREF='https://x.y/z'>Z</A>");

      expect(segments.single.link, Uri.parse('https://x.y/z'));
    });
  });

  group('Map3DAttribution', () {
    testWidgets('empieza oculto: solo se ve un botón "i" pequeño', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const Map3DAttribution(attributions: [_esri, _terrain])),
      );

      expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);
      expect(find.textContaining('Esri'), findsNothing);
      expect(find.textContaining('Mapzen'), findsNothing);
      expect(
        tester.getSize(find.byType(Map3DAttribution)),
        const Size.square(Map3DAttribution.buttonSize),
      );
    });

    testWidgets('al tocar la "i" se muestra el crédito', (tester) async {
      await tester.pumpWidget(
        _app(const Map3DAttribution(attributions: [_esri, _terrain])),
      );

      await tester.tap(find.byIcon(Icons.info_outline_rounded));
      await tester.pump();

      expect(find.text(_esri), findsOneWidget);
      expect(find.text(_terrain), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    });

    testWidgets('al volver a tocar se oculta', (tester) async {
      await tester.pumpWidget(
        _app(const Map3DAttribution(attributions: [_esri])),
      );
      await tester.tap(find.byIcon(Icons.info_outline_rounded));
      await tester.pump();
      expect(find.text(_esri), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();

      expect(find.text(_esri), findsNothing);
      expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);
    });

    testWidgets('el texto del crédito es pequeño (10)', (tester) async {
      await tester.pumpWidget(
        _app(const Map3DAttribution(attributions: [_esri])),
      );
      await tester.tap(find.byIcon(Icons.info_outline_rounded));
      await tester.pump();

      final text = tester.widget<Text>(find.text(_esri));

      expect(text.style?.fontSize, Map3DAttribution.fontSize);
      expect(Map3DAttribution.fontSize, lessThanOrEqualTo(10));
    });

    testWidgets('los enlaces van subrayados y el texto suelto no', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const Map3DAttribution(attributions: [_openFreeMap])),
      );
      await tester.tap(find.byIcon(Icons.info_outline_rounded));
      await tester.pump();

      expect(
        tester.widget<Text>(find.text('OpenStreetMap')).style?.decoration,
        TextDecoration.underline,
      );
      expect(
        tester.widget<Text>(find.text('Data from')).style?.decoration,
        TextDecoration.none,
      );
    });

    testWidgets('créditos repetidos se muestran una sola vez', (tester) async {
      await tester.pumpWidget(
        _app(const Map3DAttribution(attributions: [_esri, _esri, ' $_esri '])),
      );
      await tester.tap(find.byIcon(Icons.info_outline_rounded));
      await tester.pump();

      expect(find.text(_esri), findsOneWidget);
    });

    testWidgets('sin créditos no se dibuja nada', (tester) async {
      await tester.pumpWidget(
        _app(const Map3DAttribution(attributions: ['', '  '])),
      );

      expect(find.byType(Icon), findsNothing);
      expect(tester.getSize(find.byType(Map3DAttribution)), Size.zero);
    });

    testWidgets('puede empezar desplegado si se pide', (tester) async {
      await tester.pumpWidget(
        _app(
          const Map3DAttribution(
            attributions: [_esri],
            initiallyExpanded: true,
          ),
        ),
      );

      expect(find.text(_esri), findsOneWidget);
    });

    testWidgets('un crédito largo se parte en líneas sin salirse de la '
        'pantalla', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _app(
          const Map3DAttribution(
            attributions: [_esri, _terrain, _openFreeMap],
            initiallyExpanded: true,
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      final box = tester.getRect(find.byType(Map3DAttribution));
      expect(box.left, greaterThanOrEqualTo(0));
      expect(box.right, lessThanOrEqualTo(320));
    });

    testWidgets('en pantallas anchas el texto no pasa de 340 px', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _app(
          const Map3DAttribution(
            attributions: [_esri, _terrain, _openFreeMap],
            initiallyExpanded: true,
          ),
        ),
      );

      // 340 de texto + margen izquierdo (10) + botón (26).
      expect(
        tester.getSize(find.byType(Map3DAttribution)).width,
        lessThanOrEqualTo(340 + 10 + Map3DAttribution.buttonSize),
      );
    });

    testWidgets('lo leen los lectores de pantalla como un botón de créditos', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(const Map3DAttribution(attributions: [_esri])),
      );

      expect(
        tester.getSemantics(find.byIcon(Icons.info_outline_rounded)),
        matchesSemantics(
          label: 'Créditos del mapa',
          isButton: true,
          hasTapAction: true,
          hasExpandedState: true,
          isExpanded: false,
        ),
      );
      semantics.dispose();
    });

    testWidgets('el resto del mapa sigue recibiendo gestos', (tester) async {
      var mapTaps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => mapTaps++,
                  child: const SizedBox.expand(),
                ),
                const Align(
                  alignment: Alignment.bottomRight,
                  child: Map3DAttribution(attributions: [_esri]),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tapAt(const Offset(50, 50)); // lejos del botón
      expect(mapTaps, 1);

      await tester.tap(find.byIcon(Icons.info_outline_rounded)); // el botón
      expect(mapTaps, 1); // no llegó al mapa
    });
  });
}
