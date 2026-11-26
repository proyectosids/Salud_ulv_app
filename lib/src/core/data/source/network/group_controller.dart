import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:salud_ulv_app/src/core/config/app_config.dart';
import 'package:salud_ulv_app/src/core/data/source/network/authenticated_headers.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/group_repo.dart';
import 'package:salud_ulv_app/src/core/data/DTOs/group_dto.dart';

// UC-401 (cambios): los errores salen como GroupRequestException; "mi grupo"
// se pide a /groups/me; operaciones de los grupos de actividad.

class GroupController implements IGroupRepo {
  final http.Client _client;
  final AuthenticatedHeadersProvider _headersProvider;
  final Uri Function(String path) _apiUri;

  static const _timeout = Duration(seconds: 10);

  GroupController({
    http.Client? client,
    ITokenStorageRepo? tokenStorage,
    Uri Function(String path)? apiUri,
  }) : _client = client ?? http.Client(),
       _headersProvider = AuthenticatedHeadersProvider(
         tokenStorage: tokenStorage,
       ),
       _apiUri = apiUri ?? AppConfig.apiUri;

  @override
  Future<List<IGroup>?> getGroupsList(int typeID) async {
    final body = await _send(
      (headers) =>
          _client.get(_apiUri('/groups/get/$typeID'), headers: headers),
    );

    return (body['data'] as List)
        .map(
          (item) =>
              GroupDTO.fromJson(item as Map<String, dynamic>).toDomain(),
        )
        .toList();
  }

  @override
  Future<void> joinGroup(String userUUID, int groupID) async {
    // El backend obtiene el usuario del JWT. `userUUID` se conserva en la
    // interfaz por compatibilidad, pero no se envia por red.
    await _send(
      (headers) => _client.post(
        _apiUri('/groups/add'),
        headers: headers,
        body: jsonEncode({"groupID": groupID}),
      ),
      expectedStatus: 201,
    );
  }

  @override
  Future<MyGroups> getMyGroups() async {
    final body = await _send(
      (headers) => _client.get(_apiUri('/groups/me'), headers: headers),
    );
    return MyGroupsDTO.fromJson(body['data'] as Map<String, dynamic>);
  }

  @override
  Future<List<ActivityGroup>> getActivityGroups() async {
    final body = await _send(
      (headers) => _client.get(_apiUri('/groups/activity'), headers: headers),
    );
    return (body['data'] as List)
        .map((item) => ActivityGroupDTO.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> joinActivityGroup(int activityGroupID) async {
    await _send(
      (headers) => _client.put(
        _apiUri('/groups/activity'),
        headers: headers,
        body: jsonEncode({"activityGroupID": activityGroupID}),
      ),
    );
  }

  @override
  Future<void> leaveActivityGroup() async {
    await _send(
      // Sin cuerpo no se anuncia JSON: la API rechaza un JSON vacío.
      (headers) => _client.delete(
        _apiUri('/groups/activity'),
        headers: {...headers}..remove('Content-Type'),
      ),
    );
  }

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function(Map<String, String> headers) request, {
    int expectedStatus = 200,
  }) async {
    try {
      final headers = await _headersProvider.json();
      final response = await request(headers).timeout(_timeout);

      if (response.statusCode != expectedStatus) {
        debugPrint('Grupos: la API respondió ${response.statusCode}');
        throw GroupRequestException.fromResponse(
          response.statusCode,
          response.body,
        );
      }

      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (error) {
      debugPrint('Grupos: $error');
      throw GroupRequestException.from(error);
    }
  }
}
