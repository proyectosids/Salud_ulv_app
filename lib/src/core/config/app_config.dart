import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

abstract final class AppConfig {
  static String get _apiUrl =>
      dotenv.get('API_URL', fallback: '').trim();

  static String get otpSendPath =>
      dotenv.get('OTP_SEND_PATH', fallback: '/auth/otp/send');

  static String get otpVerifyPath =>
      dotenv.get('OTP_VERIFY_PATH', fallback: '/auth/otp/verify');

  // SOLO PARA PROBAR EN EL TELÉFONO. Con WEEKLY_SYNC_TEST_MODE=true en el .env
  // (nombre heredado del envío semanal), el envío programado de actividades se
  // ejecuta cada 15 minutos en vez de a las 12 am. En release se ignora.
  static bool get syncTestMode =>
      !kReleaseMode &&
      dotenv
              .get('WEEKLY_SYNC_TEST_MODE', fallback: 'false')
              .trim()
              .toLowerCase() ==
          'true';

  static Uri apiUri(String path) {
    if (_apiUrl.isEmpty) {
      throw StateError(
        'API_URL is not configured in the .env file.',
      );
    }

    final baseUri = Uri.tryParse(_apiUrl);

    if (baseUri == null ||
        !baseUri.hasScheme ||
        baseUri.host.isEmpty) {
      throw StateError(
        'API_URL must be an absolute HTTP(S) URL.',
      );
    }

    if (!['http', 'https'].contains(baseUri.scheme)) {
      throw StateError('API_URL must use HTTP or HTTPS.');
    }

    if (kReleaseMode && baseUri.scheme != 'https') {
      throw StateError(
        'Production API_URL must use HTTPS.',
      );
    }

    final normalizedBasePath = baseUri.path.endsWith('/')
        ? baseUri.path.substring(0, baseUri.path.length - 1)
        : baseUri.path;

    final normalizedPath = path.startsWith('/')
        ? path
        : '/$path';

    return baseUri.replace(
      path: '$normalizedBasePath$normalizedPath',
    );
  }
}