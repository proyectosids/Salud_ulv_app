// AVISO DE ACTUALIZACIÓN (archivo nuevo): consulta pública de la App Store.
// Solo se envía el identificador de la app, ningún dato de la persona.

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:salud_ulv_app/src/core/models/app_update.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/app_update_repo.dart';

class AppStoreController implements IAppStoreRepo {
  AppStoreController({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _timeout = Duration(seconds: 8);

  // Primero la tienda de México; si la app no está ahí, la consulta sin país.
  static const _countries = <String?>['mx', null];

  @override
  Future<AppUpdate?> getPublished(String bundleId) async {
    for (final country in _countries) {
      final uri = Uri.https('itunes.apple.com', '/lookup', {
        'bundleId': bundleId,
        'country': ?country,
      });
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) continue;

      final body = jsonDecode(utf8.decode(response.bodyBytes));
      final results = body is Map ? body['results'] : null;
      if (results is! List || results.isEmpty) continue;

      final app = results.first;
      if (app is! Map) continue;
      final version = app['version'];
      final storeUrl = app['trackViewUrl'];
      if (version is String && storeUrl is String) {
        return AppUpdate(version: version, storeUrl: storeUrl);
      }
    }
    return null;
  }
}
