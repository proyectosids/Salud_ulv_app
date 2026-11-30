import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salud_ulv_app/src/core/data/source/network/app_store_controller.dart';
import 'package:salud_ulv_app/src/core/usecase/app_update/check_app_update_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/app_update_gate.dart';

// Aviso de actualización: comparación de versiones, consulta a la tienda
// (simulada) y el diálogo.

const _link = 'https://apps.apple.com/app/id1';

CheckAppUpdateUseCase _check(
  String? storeVersion, {
  String installed = '1.3.0',
  List<Uri>? requests,
  bool onlyWithoutCountry = false,
}) => CheckAppUpdateUseCase(
  AppStoreController(
    client: MockClient((request) async {
      requests?.add(request.url);
      final empty =
          storeVersion == null ||
          (onlyWithoutCountry && request.url.queryParameters.containsKey('country'));
      return http.Response(
        empty
            ? '{"resultCount":0,"results":[]}'
            : '{"resultCount":1,"results":[{"version":"$storeVersion","trackViewUrl":"$_link"}]}',
        200,
      );
    }),
  ),
  () async => (bundleId: 'com.ejemplo.app', version: installed),
);

void main() {
  test('compara las versiones número por número', () {
    expect(isNewerVersion('1.3.1', '1.3.0'), isTrue);
    expect(isNewerVersion('1.10.0', '1.9.9'), isTrue);
    expect(isNewerVersion('1.3', '1.3.0'), isFalse);
    expect(isNewerVersion('1.2.6', '1.3.0'), isFalse);
  });

  test('solo avisa cuando la tienda tiene una versión mayor', () async {
    expect((await _check('1.4.0').execute())?.storeUrl, _link);
    expect(await _check('1.3.0').execute(), isNull);
    expect(await _check(null).execute(), isNull);
  });

  test('si no está en la tienda de México, consulta sin país', () async {
    final requests = <Uri>[];
    final update = await _check('1.4.0', requests: requests, onlyWithoutCountry: true).execute();

    expect(update?.version, '1.4.0');
    expect(requests.map((uri) => uri.queryParameters['country']), ['mx', null]);
  });

  test('sin internet no hay aviso ni error', () async {
    final check = CheckAppUpdateUseCase(
      AppStoreController(client: MockClient((_) async => throw http.ClientException('sin red'))),
      () async => (bundleId: 'com.ejemplo.app', version: '1.3.0'),
    );
    expect(await check.execute(), isNull);
  });

  testWidgets('"Actualizar" abre la tienda y "Después" solo cierra', (tester) async {
    for (final (button, opened) in [('Actualizar', [_link]), ('Después', <String>[])]) {
      final links = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.light,
          home: AppUpdateGate(
            useCase: _check('1.4.0'),
            openStore: (url) async => links.add(url),
            child: const Scaffold(body: Text('Inicio')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Actualización disponible'), findsOneWidget);

      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(find.text('Actualización disponible'), findsNothing);
      expect(links, opened);
    }
  });
}
