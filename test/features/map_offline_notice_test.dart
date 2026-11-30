// Aviso de "sin conexión" del mapa plano.

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart';

void main() {
  var online = false;

  setUp(() => online = false);

  TileConnection connection() => TileConnection(
    inner: MockClient((request) async {
      if (!online) throw ClientException('Failed host lookup', request.url);
      return Response('', 200);
    }),
    isReachable: (_) async => online,
  );

  Future<void> request(TileConnection c, [String host = 'tile.test']) => c
      .client
      .get(Uri.https(host, '/1.png'))
      .then<void>((_) {}, onError: (_) {});

  Future<TileConnection> pumpNotice(
    WidgetTester tester, {
    bool showRetry = true,
  }) async {
    final c = connection();
    await tester.pumpWidget(
      MaterialApp(
        // El mismo dueño que en el mapa: al salir de pantalla la cierra.
        home: MapConnectionScope(
          create: () => c,
          builder: (context, connection) =>
              MapOfflineNotice(connection: connection, showRetry: showRetry),
        ),
      ),
    );
    return c;
  }

  Future<void> fail(WidgetTester tester, TileConnection c) async {
    await request(c);
    await request(c);
    await tester.pump();
  }

  testWidgets('aparece cuando el servidor deja de responder', (tester) async {
    final c = await pumpNotice(tester);

    await request(c);
    await tester.pump();
    expect(find.text(MapOfflineNotice.message), findsNothing);

    await request(c);
    await tester.pumpAndSettle();
    expect(find.text(MapOfflineNotice.message), findsOneWidget);

    // Al cerrar el mapa no queda el temporizador de comprobación.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Reintentar lo quita y pide las teselas de nuevo', (
    tester,
  ) async {
    final c = await pumpNotice(tester);
    var resets = 0;
    c.reset.listen((_) => resets++);
    await fail(tester, c);

    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    expect(find.text(MapOfflineNotice.message), findsOneWidget);

    online = true;
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    expect(find.text(MapOfflineNotice.message), findsNothing);
    expect(resets, 1);
  });

  testWidgets('se quita solo al volver la conexión', (tester) async {
    final c = await pumpNotice(tester, showRetry: false);
    await fail(tester, c);
    expect(find.text('Reintentar'), findsNothing);

    online = true;
    await request(c, 'otro.test');
    await tester.pump();
    expect(find.text(MapOfflineNotice.message), findsOneWidget);

    await tester.pump(TileConnection.recheckEvery);
    await tester.pump();
    expect(find.text(MapOfflineNotice.message), findsNothing);
  });

  testWidgets('el mapa plano lo incluye; la imagen para compartir no', (
    tester,
  ) async {
    Future<void> pumpMap({required bool silence}) => tester.pumpWidget(
      MaterialApp(
        home: MapWidget(
          key: ValueKey(silence),
          mapController: MapController(),
          showCurrentLocation: false,
          silenceTileErrors: silence,
          createConnection: connection,
        ),
      ),
    );

    await pumpMap(silence: true);
    expect(find.byType(MapOfflineNotice), findsOneWidget);

    await pumpMap(silence: false);
    expect(find.byType(MapOfflineNotice), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
