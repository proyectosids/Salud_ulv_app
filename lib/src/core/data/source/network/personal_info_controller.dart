import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:salud_ulv_app/src/core/config/app_config.dart';
import 'package:salud_ulv_app/src/core/data/source/network/authenticated_headers.dart';
import 'package:salud_ulv_app/src/core/models/personal_info.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/personal_info_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';

// UC-502: GET y PUT /user/personal-info.

/// Día de calendario como YYYY-MM-DD, sin hora ni zona.
String isoDay(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

class PersonalInfoController implements IPersonalInfoRemoteRepo {
  final http.Client _client;
  final AuthenticatedHeadersProvider _headersProvider;
  final Uri Function(String path) _apiUri;

  static const _timeout = Duration(seconds: 10);
  static const _path = '/user/personal-info';

  PersonalInfoController({
    http.Client? client,
    ITokenStorageRepo? tokenStorage,
    Uri Function(String path)? apiUri,
  }) : _client = client ?? http.Client(),
       _headersProvider = AuthenticatedHeadersProvider(
         tokenStorage: tokenStorage,
       ),
       _apiUri = apiUri ?? AppConfig.apiUri;

  @override
  Future<PersonalInfo> fetch() async {
    final headers = await _headersProvider.json();
    final response = await _client
        .get(_apiUri(_path), headers: headers)
        .timeout(_timeout);
    _check(response);

    final data = (jsonDecode(response.body) as Map)['data'] as Map;
    final dateOfBirth = data['dateOfBirth'] as String?;
    return PersonalInfo(
      gender: data['gender'] as String?,
      dateOfBirth: dateOfBirth == null ? null : DateTime.parse(dateOfBirth),
    );
  }

  @override
  Future<void> save(PersonalInfo info) async {
    final headers = await _headersProvider.json();
    final response = await _client
        .put(
          _apiUri(_path),
          headers: headers,
          body: jsonEncode({
            'gender': info.gender,
            'dateOfBirth': isoDay(info.dateOfBirth!),
          }),
        )
        .timeout(_timeout);
    _check(response);
  }

  void _check(http.Response response) {
    if (isSuccessfulHttpStatus(response.statusCode)) return;
    throw PersonalInfoRequestException(switch (response.statusCode) {
      401 => 'Tu sesión no es válida. Inicia sesión nuevamente.',
      422 => 'La fecha de nacimiento no es válida.',
      _ => 'No se pudieron guardar tus datos. Inténtalo más tarde.',
    });
  }
}
