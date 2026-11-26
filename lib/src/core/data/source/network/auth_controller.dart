import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:salud_ulv_app/src/core/config/app_config.dart';
import 'package:salud_ulv_app/src/core/models/member.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/auth_repo.dart';
import 'package:salud_ulv_app/src/core/models/user.dart';
import 'package:salud_ulv_app/src/core/data/DTOs/member_dto.dart';
import 'package:salud_ulv_app/src/core/data/DTOs/user_dto.dart';

class AuthHTTPController implements IAuthExtRepo {
  AuthHTTPController({http.Client? client, Uri Function(String path)? apiUri})
    : _client = client ?? http.Client(),
      _apiUri = apiUri ?? AppConfig.apiUri;

  final http.Client _client;
  final Uri Function(String path) _apiUri;

  // La API responde 400 {"field": "firstname", "maxLength": 15} cuando un dato no
  // cabe en la base (antes era un 500 genérico "No fue posible crear la cuenta").
  static String _invalidDataMessage(String body) {
    try {
      final data = jsonDecode(body);
      final field = data is Map ? data['field'] : null;
      final maxLength = data is Map ? data['maxLength'] : null;
      final name = switch (field) {
        'firstname' => 'El nombre',
        'surname' => 'El apellido paterno',
        'lastname' => 'El apellido materno',
        'email' => 'El correo',
        'userCode' => 'La matrícula',
        _ => null,
      };
      if (name != null && maxLength != null) {
        return '$name no puede tener más de $maxLength caracteres.';
      }
      if (name != null) return '$name es demasiado largo.';
    } catch (_) {
      // cuerpo que no es JSON: se usa el mensaje general
    }
    return 'Revisa los datos ingresados e inténtalo nuevamente.';
  }

  @override
  Future<bool> userExists(String userCode, String email) async {
    try {
      final request = await _client
          .post(
            _apiUri('/auth/user/exists'),
            headers: {'Content-Type': 'application/json'},

            body: jsonEncode({"userCode": userCode, "email": email}),
          )
          .timeout(
            Duration(seconds: 10),
            onTimeout: () {
              throw Exception('Request timed out');
            },
          );

      if (request.statusCode == 200) {
        debugPrint(request.statusCode.toString());
        return true;
        // throw Exception('Error al registrar usuario');
      }

      return false;
    } catch (e) {
      debugPrint(' $e');
      rethrow;
    }
  }

  @override
  Future<bool> registerMember(
    User user,
    String password,
    int typeID,
    String verificationToken,
  ) async {
    try {
      final userData = UserDTO.fromDomain(user).toJson();

      final body = jsonEncode({
        "user": userData,
        "password": password,
        "typeID": typeID,
        "verificationToken": verificationToken,
      });

      final request = await _client
          .post(
            _apiUri('/auth/register'),
            headers: {'Content-Type': 'application/json'},

            body: body,
          )
          .timeout(
            Duration(seconds: 10),
            onTimeout: () {
              throw Exception('Request timed out');
            },
          );

      if (request.statusCode != 201) {
        debugPrint(request.statusCode.toString());
        throw AuthRequestException(switch (request.statusCode) {
          400 => _invalidDataMessage(request.body),
          403 => 'La verificación de correo expiró. Solicita un código nuevo.',
          409 => 'Ya existe una cuenta con ese correo o matrícula.',
          _ => 'No fue posible crear la cuenta. Inténtalo nuevamente.',
        });
      }

      return true; // registered in API
    } catch (e) {
      debugPrint(' $e');
      throw AuthRequestException.from(e);
    }
  }

  @override
  Future<String?> loginWithEmailOrCode(String input, String password) async {
    try {
      // debugPrint(_apiUri('/auth/login').toString());

      final request = await _client
          .post(
            _apiUri('/auth/login'),
            headers: {'Content-Type': 'application/json'},

            body: jsonEncode({
              "input": input.toString(),
              "password": password.toString(),
            }),
          )
          .timeout(
            Duration(seconds: 10),
            onTimeout: () {
              throw Exception('Request timed out');
            },
          );

      if (request.statusCode != 200) {
        debugPrint(request.statusCode.toString());
        throw AuthRequestException(
          request.statusCode == 401
              ? 'Usuario o contraseña incorrectos.'
              : 'No fue posible iniciar sesión. Inténtalo nuevamente.',
        );
      }

      debugPrint(request.statusCode.toString());

      final body = jsonDecode(request.body);
      final token = body['token'] as String;

      return token;
    } catch (e) {
      debugPrint(' $e');
      throw AuthRequestException.from(e);
    }
  }

  @override
  Future<void> resetPasswordWithEmail(
    String email,
    String newPassword,
    String verificationToken,
  ) async {
    try {
      final response = await _client.post(
        _apiUri('/auth/changePw'),
        headers: {'Content-Type': 'application/json'},

        body: jsonEncode({
          "email": email,
          "newPassword": newPassword,
          "verificationToken": verificationToken,
        }),
      );

      if (response.statusCode != 200) {
        debugPrint(response.statusCode.toString());
        throw Exception('Error al cambiar contraseña');
      }
    } catch (e) {
      debugPrint(' $e');
      rethrow;
    }
  }

  Future<void> registerMemberInfo(MemberInfo info) async {
    try {
      final data = MemberInfoDTO.fromDomain(info).toJson();

      final response = await _client
          .post(
            _apiUri('/auth/saveMemberInfo'),
            headers: {'Content-Type': 'application/json'},

            body: jsonEncode({data}),
          )
          .timeout(
            Duration(seconds: 10),
            onTimeout: () {
              throw Exception('Request timed out');
            },
          );

      if (response.statusCode != 200) {
        debugPrint(response.statusCode.toString());
        throw Exception('Error');
      }
    } catch (e) {
      debugPrint(' $e');
      rethrow;
    }
  }

  @override
  Future<void> deleteAccount(String email, String authToken) async {
    try {
      final response = await _client.delete(
        _apiUri('/auth/deleteAcc'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $authToken',
        },

        body: jsonEncode({"email": email}),
      );

      if (response.statusCode != 200) {
        debugPrint(response.statusCode.toString());
        throw Exception('Error al borrar usuario');
      }

      return;
    } catch (e) {
      debugPrint(' $e');
      rethrow;
    }
  }

  // Renovación de sesión (método nuevo): la API verifica el token vigente y
  // devuelve uno nuevo con los datos actuales del usuario.
  @override
  Future<String> refreshSession(String authToken) async {
    // La petición no lleva cuerpo, así que tampoco lleva Content-Type: la API
    // (Fastify) rechaza un "application/json" con el cuerpo vacío.
    final response = await _client
        .post(
          _apiUri('/auth/refresh'),
          headers: {'Authorization': 'Bearer $authToken'},
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      debugPrint('Session renewal rejected: ${response.statusCode}');
      throw const AuthRequestException('No se pudo renovar la sesión.');
    }

    final token = jsonDecode(response.body)['token'];
    if (token is! String || token.isEmpty) {
      throw const AuthRequestException('No se pudo renovar la sesión.');
    }
    return token;
  }
}

class AuthRequestException implements Exception {
  const AuthRequestException(this.message);

  /// Convierte lo que lance la petición en un mensaje para la persona: sin red /
  /// tiempo agotado se dice claramente; un [AuthRequestException] ya redactado
  /// se conserva.
  factory AuthRequestException.from(Object error) {
    if (error is AuthRequestException) return error;
    final text = error.toString();
    if (error is SocketException ||
        error is TimeoutException ||
        error is http.ClientException ||
        text.contains('timed out')) {
      return const AuthRequestException(
        'No se pudo conectar con el servidor. Revisa tu conexión a internet e inténtalo de nuevo.',
      );
    }
    return const AuthRequestException(
      'Ocurrió un problema inesperado. Inténtalo nuevamente.',
    );
  }

  final String message;

  @override
  String toString() => message;
}
