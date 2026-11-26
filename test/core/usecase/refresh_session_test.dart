import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salud_ulv_app/src/core/data/source/network/auth_controller.dart';
import 'package:salud_ulv_app/src/core/models/roles.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/auth_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/auth_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/auth/check_auth_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/auth/refresh_session_usecase.dart';

import '../../helpers/session_fakes.dart';

// Renovación de sesión: cada vez que se abre la app con un token vigente se
// cambia por uno nuevo (21 días); si no se puede, no pasa nada.

class _FakeAuthApi implements IAuthExtRepo {
  String? tokenToReturn = 'renewed-token';
  Object? error;
  final received = <String>[];

  @override
  Future<String> refreshSession(String authToken) async {
    received.add(authToken);
    if (error != null) throw error!;
    return tokenToReturn!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUsers implements IUserLocalRepo {
  @override
  Future<String?> getCurrentRole(String userUUID) async => RoleStrings.member;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SpyRefresh implements IRefreshSessionUseCase {
  int calls = 0;
  Completer<bool>? gate;

  @override
  Future<bool> execute() {
    calls++;
    return gate?.future ?? Future.value(true);
  }
}

void main() {
  group('RefreshSessionUseCase', () {
    test('cambia el token vigente por el nuevo que entrega la API', () async {
      final storage = MemoryTokenStorage('current-token');
      final api = _FakeAuthApi();

      final renewed = await RefreshSessionUseCase(
        storage,
        FakeTokenRepo(),
        api,
      ).execute();

      expect(renewed, isTrue);
      expect(api.received, ['current-token']);
      expect(storage.token, 'renewed-token');
    });

    test('con el token vencido no pide la renovación y lo conserva', () async {
      final storage = MemoryTokenStorage('an-expired-token');
      final api = _FakeAuthApi();

      final renewed = await RefreshSessionUseCase(
        storage,
        FakeTokenRepo(),
        api,
      ).execute();

      expect(renewed, isFalse);
      expect(api.received, isEmpty);
      expect(storage.token, 'an-expired-token');
    });

    test('sin sesión no hace nada', () async {
      final api = _FakeAuthApi();
      final renewed = await RefreshSessionUseCase(
        MemoryTokenStorage(),
        FakeTokenRepo(),
        api,
      ).execute();
      expect(renewed, isFalse);
      expect(api.received, isEmpty);
    });

    test('si la API falla (sin internet, 401...) se queda con el token actual y no lanza', () async {
      final storage = MemoryTokenStorage('current-token');
      final api = _FakeAuthApi()..error = Exception('sin internet');

      final renewed = await RefreshSessionUseCase(
        storage,
        FakeTokenRepo(),
        api,
      ).execute();

      expect(renewed, isFalse);
      expect(storage.token, 'current-token');
    });

  });

  group('AuthHTTPController.refreshSession (petición real a POST /auth/refresh)', () {
    AuthHTTPController controllerFor(
      http.Response Function(http.Request) respond,
      List<http.Request> log,
    ) {
      return AuthHTTPController(
        apiUri: (path) => Uri.parse('https://api.example.test$path'),
        client: MockClient((request) async {
          log.add(request);
          return respond(request);
        }),
      );
    }

    test('envía el token vigente y devuelve el nuevo', () async {
      final log = <http.Request>[];
      final controller = controllerFor(
        (_) => http.Response('{"message":"ok","token":"new-jwt"}', 200),
        log,
      );

      final token = await controller.refreshSession('old-jwt');

      expect(token, 'new-jwt');
      expect(log.single.method, 'POST');
      expect(log.single.url.path, '/auth/refresh');
      expect(log.single.headers['Authorization'], 'Bearer old-jwt');
    });

    test('no lleva cuerpo ni Content-Type JSON: la API rechaza un JSON vacío', () async {
      // Contra la API real, "Content-Type: application/json" con el cuerpo
      // vacío responde error (lo detectó la prueba de punta a punta).
      final log = <http.Request>[];
      final controller = controllerFor(
        (_) => http.Response('{"token":"new-jwt"}', 200),
        log,
      );

      await controller.refreshSession('old-jwt');

      expect(log.single.body, isEmpty);
      expect(
        log.single.headers['content-type'] ?? '',
        isNot(contains('application/json')),
      );
    });

    test('si la API no renueva (401) lanza y no devuelve token', () async {
      final controller = controllerFor((_) => http.Response('{}', 401), []);
      await expectLater(
        controller.refreshSession('old-jwt'),
        throwsA(isA<AuthRequestException>()),
      );
    });

    test('una respuesta sin token se rechaza', () async {
      for (final body in ['{}', '{"token":""}', '{"token":null}']) {
        final controller = controllerFor((_) => http.Response(body, 200), []);
        await expectLater(
          controller.refreshSession('old-jwt'),
          throwsA(isA<AuthRequestException>()),
          reason: body,
        );
      }
    });
  });

  group('CheckAuthUsecase al abrir la app', () {
    CheckAuthUsecase checkWith(
      MemoryTokenStorage storage,
      IRefreshSessionUseCase? refresh,
    ) {
      return CheckAuthUsecase(
        storage,
        FakeTokenRepo(),
        FakeUserSession(storage),
        _FakeUsers(),
        refreshSession: refresh,
      );
    }

    test('con un token vigente renueva la sesión y entra como siempre', () async {
      final refresh = _SpyRefresh();

      final role = await checkWith(MemoryTokenStorage('valid'), refresh).execute();

      expect(role, UserRole.member);
      expect(refresh.calls, 1);
    });

    test('no espera a la renovación: si tarda, la app abre igual', () async {
      final refresh = _SpyRefresh()..gate = Completer<bool>(); // nunca termina

      final role = await checkWith(MemoryTokenStorage('valid'), refresh)
          .execute()
          .timeout(const Duration(seconds: 1));

      expect(role, UserRole.member);
      expect(refresh.calls, 1);
    });

    test('con el token vencido borra la sesión y no intenta renovar', () async {
      final refresh = _SpyRefresh();
      final storage = MemoryTokenStorage('an-expired-token');

      final role = await checkWith(storage, refresh).execute();

      expect(role, isNull);
      expect(storage.token, isNull);
      expect(refresh.calls, 0);
    });

    test('sin renovación configurada funciona como antes', () async {
      final role = await checkWith(MemoryTokenStorage('valid'), null).execute();
      expect(role, UserRole.member);
    });
  });
}
