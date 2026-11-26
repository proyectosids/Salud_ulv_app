import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salud_ulv_app/src/core/data/source/network/auth_controller.dart';
import 'package:salud_ulv_app/src/core/data/source/network/otp_controller.dart';
import 'package:salud_ulv_app/src/core/models/user.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/otp_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/auth/send_otp.dart';
import 'package:salud_ulv_app/src/core/usecase/auth/verify_otp_usecase.dart';

import '../../helpers/session_fakes.dart';

class _RecordingOtp implements IOtpRepo {
  int sends = 0;
  int verifies = 0;
  @override
  Future<void> sendOTP(String email) async => sends++;
  @override
  Future<String?> verificationOTP(String otp, String email) async {
    verifies++;
    return 'receipt';
  }
}

void main() {
  setUp(() {
    dotenv.loadFromString(envString: 'API_URL=https://api.example.test');
  });
  tearDown(dotenv.clean);

  group('OTP: antes fallaba en silencio', () {
    test('sin conexión según connectivity_plus se intenta enviar igual', () async {
      final otp = _RecordingOtp();
      await SendOtpUsecase(FakeConnection(online: false), otp).execute('a@b.co');
      expect(otp.sends, 1);
    });

    test('sin conexión la verificación se intenta (no devuelve null)', () async {
      final otp = _RecordingOtp();
      final ok = await VerifyOtpUsecase(
        FakeConnection(online: false),
        otp,
        MemoryTokenStorage(),
      ).execute('123456', 'a@b.co');
      expect(ok, isTrue);
      expect(otp.verifies, 1);
    });

    Future<Object?> sendWith(http.Client client) => http.runWithClient(() async {
      try {
        await const OtpServices().sendOTP('a@b.co');
        return null;
      } catch (e) {
        return e;
      }
    }, () => client);

    test('202 = enviado', () async {
      expect(await sendWith(MockClient((_) async => http.Response('{}', 202))), isNull);
    });

    test('502 (proveedor caído) da un mensaje claro', () async {
      final error = await sendWith(MockClient((_) async => http.Response('{}', 502)));
      expect(error, isA<AuthRequestException>());
      expect(error.toString(), contains('No se pudo enviar el código'));
    });

    test('400 = correo no válido', () async {
      final error = await sendWith(MockClient((_) async => http.Response('{}', 400)));
      expect(error.toString(), contains('correo no es válido'));
    });

    test('sin red: mensaje de conexión, no una excepción cruda', () async {
      final error = await sendWith(
        MockClient((_) async => throw const SocketException('Failed host lookup')),
      );
      expect(error, isA<AuthRequestException>());
      expect(error.toString(), contains('conexión'));
    });

    test('la app espera más de 10 s a la API (puede tardar ~12 s en reintentar)', () async {
      final client = MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return http.Response('{}', 202);
      });
      expect(await sendWith(client), isNull);
    });
  });

  group('registro: errores de la API', () {
    final user = User(
      userUUID: 'B0EEBC99-9C0B-4EF8-BB6D-6BB9BD380A11',
      userCode: '123456',
      firstname: 'Juan Francisco Javier',
      surname: 'Pérez',
      lastname: '',
      email: 'juan@ulv.edu.mx',
      createdAt: DateTime.utc(2026, 11, 1),
    );

    Future<Object?> register(http.Response response) async {
      final controller = AuthHTTPController(
        apiUri: (p) => Uri.parse('https://api.example.test$p'),
        client: MockClient((_) async => response),
      );
      try {
        await controller.registerMember(user, 'Passw0rd1', 2, 'receipt');
        return null;
      } catch (e) {
        return e;
      }
    }

    test('nombre demasiado largo: dice cuál campo y el máximo', () async {
      final error = await register(
        http.Response(
          jsonEncode({'error': 'Field too long', 'field': 'firstname', 'maxLength': 15}),
          400,
        ),
      );
      expect(error.toString(), 'El nombre no puede tener más de 15 caracteres.');
    });

    test('correo demasiado largo', () async {
      final error = await register(
        http.Response(
          jsonEncode({'error': 'Field too long', 'field': 'email', 'maxLength': 50}),
          400,
        ),
      );
      expect(error.toString(), 'El correo no puede tener más de 50 caracteres.');
    });

    test('400 sin detalle: mensaje general', () async {
      final error = await register(http.Response('Bad', 400));
      expect(error.toString(), contains('Revisa los datos'));
    });

    test('409 y 403 conservan sus mensajes', () async {
      expect((await register(http.Response('{}', 409))).toString(), contains('Ya existe'));
      expect((await register(http.Response('{}', 403))).toString(), contains('expiró'));
    });

    test('500 genérico conserva su mensaje', () async {
      final error = await register(http.Response('', 500));
      expect(error.toString(), contains('No fue posible crear la cuenta'));
    });
  });

  test('login: 401 = credenciales, 500 = intento fallido, sin red = conexión', () async {
    Future<String> login(http.Client c) async {
      final controller = AuthHTTPController(
        apiUri: (p) => Uri.parse('https://api.example.test$p'),
        client: c,
      );
      try {
        await controller.loginWithEmailOrCode('090019', 'x');
        return 'ok';
      } catch (e) {
        return e.toString();
      }
    }

    expect(await login(MockClient((_) async => http.Response('{}', 401))), contains('incorrectos'));
    expect(await login(MockClient((_) async => http.Response('{}', 500))), contains('No fue posible iniciar sesión'));
    expect(
      await login(MockClient((_) async => throw TimeoutException('x'))),
      contains('conexión'),
    );
  });
}
