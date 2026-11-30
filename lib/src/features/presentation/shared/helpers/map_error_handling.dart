// ERRORES DE RED DE LOS MAPAS (archivo nuevo)
//
// Un mapa que no puede descargar teselas no debe tumbar ni dejar en blanco la
// app. Aquí está lo común:
//  • [installMapErrorSafetyNet]: red de seguridad para un error de red de un
//    mapa que nadie haya capturado.
//  • [MapConnectionMonitor]: decide si un mapa 3D que ya había cargado perdió
//    la conexión, para volver al mapa plano.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;

/// Servidor de los mapas 3D.
const String map3DHost = 'tiles.openfreemap.org';

const List<String> _mapHosts = [
  map3DHost,
  'openstreetmap.org',
  'arcgisonline.com',
  'cartocdn.com',
  'elevation-tiles-prod',
];

/// true = es un fallo de red al hablar con un servidor de mapas.
bool isMapNetworkError(Object error) {
  final isNetwork =
      error is SocketException ||
      error is HttpException ||
      error is TlsException ||
      error is TimeoutException ||
      error is ClientException;
  if (!isNetwork) return false;
  final text = error.toString();
  return _mapHosts.any(text.contains);
}

/// Anota y da por atendidos los errores de red de los mapas que lleguen sin
/// capturar. Los demás errores siguen su camino de siempre.
void installMapErrorSafetyNet() {
  final dispatcher = PlatformDispatcher.instance;
  final previous = dispatcher.onError;
  dispatcher.onError = (error, stack) {
    if (isMapNetworkError(error)) {
      debugPrint('Mapa sin conexión: $error');
      return true;
    }
    return previous?.call(error, stack) ?? false;
  };
}

/// Cuenta los fallos de descarga de un mapa. Con [errorsToCheck] dentro de
/// [window] comprueba el servidor y, si no responde, llama a [onLost]. Así una
/// tesela suelta que falla (mala señal) no cambia el mapa.
class MapConnectionMonitor {
  MapConnectionMonitor({
    required this.onLost,
    Future<bool> Function()? isReachable,
    DateTime Function()? now,
  }) : _isReachable = isReachable ?? canReachMap3DServer,
       _now = now ?? DateTime.now;

  static const int errorsToCheck = 2;
  static const Duration window = Duration(seconds: 30);

  final VoidCallback onLost;
  final Future<bool> Function() _isReachable;
  final DateTime Function() _now;

  final List<DateTime> _errors = [];
  bool _checking = false;
  bool _disposed = false;

  Future<void> reportError() async {
    if (_disposed || _checking) return;

    final time = _now();
    _errors
      ..removeWhere((previous) => time.difference(previous) > window)
      ..add(time);
    if (_errors.length < errorsToCheck) return;

    _checking = true;
    var reachable = false;
    try {
      reachable = await _isReachable();
    } catch (error) {
      debugPrint('Mapa: no se pudo comprobar la conexión ($error)');
    } finally {
      _checking = false;
      _errors.clear();
    }
    if (!reachable && !_disposed) onLost();
  }

  void dispose() => _disposed = true;
}

Future<bool> canReachMap3DServer() => canReachHost(map3DHost);

/// Abre y cierra una conexión: una respuesta de DNS guardada no basta para
/// saber si hay red.
Future<bool> canReachHost(String host) async {
  try {
    final socket = await Socket.connect(
      host,
      443,
      timeout: const Duration(seconds: 5),
    );
    socket.destroy();
    return true;
  } on Exception {
    return false;
  }
}
