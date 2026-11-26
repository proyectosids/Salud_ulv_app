import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:salud_ulv_app/src/core/config/app_config.dart';
import 'package:salud_ulv_app/src/core/data/DTOs/activity_request_dto.dart';
import 'package:salud_ulv_app/src/core/data/source/network/authenticated_headers.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/activity_sync_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';

// UC-402: cada actividad se envía a la ruta de su tipo.
class ExerciseController implements IActivityExtRepo {
  final http.Client _client;
  final AuthenticatedHeadersProvider _headersProvider;
  final Uri Function(String path) _apiUri;

  static const _timeout = Duration(seconds: 10);

  ExerciseController({
    http.Client? client,
    ITokenStorageRepo? tokenStorage,
    Uri Function(String path)? apiUri,
  }) : _client = client ?? http.Client(),
       _headersProvider = AuthenticatedHeadersProvider(tokenStorage: tokenStorage),
       _apiUri = apiUri ?? AppConfig.apiUri;

  @override
  Future<void> send(IPhysicalActivity activity) async {
    final request = ActivityRequestDTO.fromDomain(activity);
    final response = await _client
        .post(
          _apiUri('/exercise/${request.type}'),
          headers: await _headersProvider.json(),
          body: jsonEncode(request.body),
        )
        .timeout(_timeout);
    _check(response.statusCode);
  }

  @override
  Future<void> delete(PendingActivityDeletion deletion) async {
    final type = ActivityRequestDTO.typeOfCategory(deletion.categoryID);
    final headers = await _headersProvider.json();
    // Sin cuerpo no se declara que se envía JSON (la API lo rechazaría).
    headers.remove('Content-Type');
    final response = await _client
        .delete(_apiUri('/exercise/$type/${deletion.activityID}'), headers: headers)
        .timeout(_timeout);
    _check(response.statusCode);
  }

  void _check(int statusCode) {
    if (!isSuccessfulHttpStatus(statusCode)) throw ActivityRejectedException(statusCode);
  }
}
