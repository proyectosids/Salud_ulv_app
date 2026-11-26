
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:salud_ulv_app/src/core/data/source/network/authenticated_headers.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';

// UC-401 (cambios): getMemberGroup(groupID) se sustituye por getMyGroups() (la
// API sabe cuáles son los grupos de la persona), operaciones de los grupos de
// actividad y GroupRequestException con mensajes para la persona.

abstract class IGroupRepo{
  Future<List<IGroup>?> getGroupsList(int typeID);
  Future<void> joinGroup(String userUUID, int groupID);
  Future<MyGroups> getMyGroups();

  Future<List<ActivityGroup>> getActivityGroups();
  /// Unirse a un grupo de actividad o cambiar a otro.
  Future<void> joinActivityGroup(int activityGroupID);
  Future<void> leaveActivityGroup();
}

/// Fallo de una operación de grupos con un mensaje que se puede mostrar.
class GroupRequestException implements Exception {
  const GroupRequestException(this.message, {this.code});

  /// Convierte lo que lance la petición en un mensaje para la persona.
  factory GroupRequestException.from(Object error) {
    if (error is GroupRequestException) return error;
    if (error is AuthenticationRequiredException) {
      return GroupRequestException(error.message);
    }
    if (error is SocketException ||
        error is TimeoutException ||
        error is http.ClientException) {
      return const GroupRequestException(
        'No se pudo conectar con el servidor. Revisa tu conexión a internet e inténtalo de nuevo.',
      );
    }
    return const GroupRequestException(
      'Ocurrió un problema inesperado. Inténtalo nuevamente.',
    );
  }

  /// Respuesta de error de la API (ver "code" en httpRequests.http).
  factory GroupRequestException.fromResponse(int status, String body) {
    String? code;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) code = decoded['code'] as String?;
    } catch (_) {
      // Respuesta que no es JSON (p. ej. un proxy): se usa el estado.
    }

    final message = switch (code) {
      'ALREADY_IN_GROUP' => 'Ya perteneces a un grupo.',
      'GROUP_NOT_JOINABLE' => 'Elige un grupo del nivel más bajo.',
      'GROUP_NOT_FOUND' => 'Ese grupo ya no está disponible.',
      'MEMBER_TYPE_MISSING' =>
        'Tu cuenta no tiene ocupación registrada (estudiante o empleado). Contacta a Salud ULV.',
      _ when status == 401 => 'Tu sesión expiró. Inicia sesión nuevamente.',
      _ => 'No se pudo completar la operación. Inténtalo más tarde.',
    };
    return GroupRequestException(message, code: code);
  }

  static const alreadyInGroup = 'ALREADY_IN_GROUP';

  final String message;
  final String? code;

  @override
  String toString() => message;
}
