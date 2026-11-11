import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salud_ulv_app/src/core/data/DTOs/anthro_dto.dart';

import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';

class AnthroMockController {
  late final http.Client _client;

  AnthroMockController() {
    _client = MockClient(_mockRequest);
  }

  Uri _apiUri(String path) {
    return Uri.parse('https://api.example.test$path');
  }

  Future<http.Response> _mockRequest(http.Request request) async {
    await Future.delayed(const Duration(milliseconds: 500));

    if (request.method == 'GET' &&
        request.url.path == '/anthropometric/get/all') {
      return http.Response(
        jsonEncode({
          'data': _mockAnthropometrics,
        }),
        200,
        headers: {
          'Content-Type': 'application/json',
        },
      );
    }

    return http.Response(
      jsonEncode({
        'message': 'Endpoint not found',
      }),
      404,
    );
  }

  Future<List<Anthropometrics>?> getAll() async {
    try {
      final response = await _client
          .get(
            _apiUri('/anthropometric/get/all'),
            headers: {
              'Content-Type': 'application/json',
            },
          )
          .timeout(
            const Duration(seconds: 5),
            onTimeout: () {
              throw Exception('Request timed out');
            },
          );

      if (response.statusCode != 200) {
        debugPrint(response.statusCode.toString());
        throw Exception('Couldnt get data');
      }

      final body = jsonDecode(response.body);

      debugPrint('Taking mock data from API');

      return (body['data'] as List)
          .map(
            (item) => AnthropometricsDTO.fromJson(
              item as Map<String, dynamic>,
            ).toDomain(),
          )
          .toList();
    } catch (e) {
      rethrow;
    }
  }

  void dispose() {
    _client.close();
  }

  // ─────────────────────────────────────────────
  // MOCK DATA
  // ─────────────────────────────────────────────

  static final List<Map<String, dynamic>> _mockAnthropometrics = [
    {
      'anthropometricID': 'ANTHRO-001',
      'height': 170.0,
      'weight': 72.0,
      'smm': 29.5,
      'fatMass': 16.0,
      'bodyFatPercentage': 22.2,
      'bmi': 24.9,
      'whr': 0.91,
      'registeredAt': '2026-01-05T10:00:00.000Z',
    },
    {
      'anthropometricID': 'ANTHRO-002',
      'height': 170.0,
      'weight': 71.5,
      'smm': 29.8,
      'fatMass': 15.7,
      'bodyFatPercentage': 22.0,
      'bmi': 24.7,
      'whr': 0.90,
      'registeredAt': '2026-01-12T10:00:00.000Z',
    },
    {
      'anthropometricID': 'ANTHRO-003',
      'height': 170.0,
      'weight': 71.0,
      'smm': 30.0,
      'fatMass': 15.4,
      'bodyFatPercentage': 21.7,
      'bmi': 24.6,
      'whr': 0.90,
      'registeredAt': '2026-01-19T10:00:00.000Z',
    },
    {
      'anthropometricID': 'ANTHRO-004',
      'height': 170.0,
      'weight': 70.8,
      'smm': 30.2,
      'fatMass': 15.1,
      'bodyFatPercentage': 21.3,
      'bmi': 24.5,
      'whr': 0.89,
      'registeredAt': '2026-01-26T10:00:00.000Z',
    },
    {
      'anthropometricID': 'ANTHRO-005',
      'height': 170.0,
      'weight': 70.2,
      'smm': 30.5,
      'fatMass': 14.8,
      'bodyFatPercentage': 21.1,
      'bmi': 24.3,
      'whr': 0.89,
      'registeredAt': '2026-02-02T10:00:00.000Z',
    },
    {
      'anthropometricID': 'ANTHRO-006',
      'height': 170.0,
      'weight': 69.8,
      'smm': 30.8,
      'fatMass': 14.5,
      'bodyFatPercentage': 20.8,
      'bmi': 24.2,
      'whr': 0.88,
      'registeredAt': '2026-02-09T10:00:00.000Z',
    },
    {
      'anthropometricID': 'ANTHRO-007',
      'height': 170.0,
      'weight': 69.5,
      'smm': 31.0,
      'fatMass': 14.2,
      'bodyFatPercentage': 20.4,
      'bmi': 24.0,
      'whr': 0.88,
      'registeredAt': '2026-02-16T10:00:00.000Z',
    },
    {
      'anthropometricID': 'ANTHRO-008',
      'height': 170.0,
      'weight': 69.0,
      'smm': 31.2,
      'fatMass': 13.9,
      'bodyFatPercentage': 20.1,
      'bmi': 23.9,
      'whr': 0.87,
      'registeredAt': '2026-02-23T10:00:00.000Z',
    },
    {
      'anthropometricID': 'ANTHRO-009',
      'height': 170.0,
      'weight': 68.7,
      'smm': 31.5,
      'fatMass': 13.6,
      'bodyFatPercentage': 19.8,
      'bmi': 23.8,
      'whr': 0.87,
      'registeredAt': '2026-03-02T10:00:00.000Z',
    },
    {
      'anthropometricID': 'ANTHRO-010',
      'height': 170.0,
      'weight': 68.2,
      'smm': 31.8,
      'fatMass': 13.3,
      'bodyFatPercentage': 19.5,
      'bmi': 23.6,
      'whr': 0.86,
      'registeredAt': '2026-03-09T10:00:00.000Z',
    },
    {
      'anthropometricID': 'ANTHRO-011',
      'height': 170.0,
      'weight': 67.8,
      'smm': 32.0,
      'fatMass': 12.9,
      'bodyFatPercentage': 19.0,
      'bmi': 23.5,
      'whr': 0.85,
      'registeredAt': '2026-03-16T10:00:00.000Z',
    },
    {
      'anthropometricID': 'ANTHRO-012',
      'height': 170.0,
      'weight': 67.5,
      'smm': 32.3,
      'fatMass': 12.6,
      'bodyFatPercentage': 18.7,
      'bmi': 23.4,
      'whr': 0.85,
      'registeredAt': '2026-03-23T10:00:00.000Z',
    },
    {
      'anthropometricID': 'ANTHRO-013',
      'height': 170.0,
      'weight': 67.0,
      'smm': 32.7,
      'fatMass': 12.2,
      'bodyFatPercentage': 18.2,
      'bmi': 23.2,
      'whr': 0.84,
      'registeredAt': '2026-03-30T10:00:00.000Z',
    },
    {
      'anthropometricID': 'ANTHRO-014',
      'height': 170.0,
      'weight': 66.5,
      'smm': 33.0,
      'fatMass': 11.8,
      'bodyFatPercentage': 17.7,
      'bmi': 23.0,
      'whr': 0.83,
      'registeredAt': '2026-04-06T10:00:00.000Z',
    },
    {
      'anthropometricID': 'ANTHRO-015',
      'height': 170.0,
      'weight': 66.0,
      'smm': 33.3,
      'fatMass': 11.5,
      'bodyFatPercentage': 17.4,
      'bmi': 22.8,
      'whr': 0.82,
      'registeredAt': '2026-04-13T10:00:00.000Z',
    },
  ];
}