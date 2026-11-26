// ARRANQUE Y PARADA DEL SERVICIO EN SEGUNDO PLANO (archivo nuevo)
//
// Dos fallos que corrige, ambos por mandar órdenes a ciegas:
//  • Al iniciar justo después de terminar otra actividad, el servicio anterior
//    aún figuraba "en marcha", no se arrancaba otro y después se cerraba: la
//    actividad quedaba sin servicio ni notificación.
//  • Una orden de parar enviada antes de que el servicio escuchara se perdía y
//    el servicio quedaba encendido.
//
// Ahora la app insiste hasta que el servicio confirma que está escuchando
// ([ensureServiceReady]) y el servicio anula un cierre pendiente si la app lo
// vuelve a pedir ([ServiceStopGuard]).
//
// Dart puro (sin plugin) para poder probarlo.

import 'dart:async';

/// App → servicio: "te necesito" ({id}).
const serviceKeepAliveMessage = 'service.keepAlive';

/// Servicio → app: "estoy escuchando y no me voy a cerrar" ({id}).
const serviceReadyMessage = 'service.ready';

/// Lado del servicio: evita que un cierre pedido antes se lleve por delante una
/// actividad nueva.
class ServiceStopGuard {
  int _requests = 0;
  bool _stopping = false;

  /// Se toma al decidir cerrar y se comprueba con [canStop] tras esperar.
  int get ticket => _requests;

  /// La app vuelve a pedir el servicio: anula los cierres pendientes. false si
  /// ya se está cerrando (la app debe arrancar otro).
  bool keepAlive() {
    if (_stopping) return false;
    _requests++;
    return true;
  }

  bool canStop(int ticket) => !_stopping && ticket == _requests;

  void markStopping() => _stopping = true;
}

/// Lado de la app: arranca el servicio si hace falta y repite [ping] hasta que
/// [ready] se complete. false si no respondió dentro de [timeout].
Future<bool> ensureServiceReady({
  required Future<bool> Function() isRunning,
  required Future<void> Function() start,
  required void Function() ping,
  required Future<void> ready,
  Duration retryEvery = const Duration(milliseconds: 300),
  Duration timeout = const Duration(seconds: 8),
}) async {
  var answered = false;
  final answer = ready.then((_) {
    answered = true;
  });
  final watch = Stopwatch()..start();

  while (watch.elapsed < timeout) {
    // Se vuelve a mirar en cada vuelta: el servicio anterior puede terminar de
    // cerrarse mientras se espera.
    if (!await isRunning()) await start();
    ping();
    await Future.any([answer, Future<void>.delayed(retryEvery)]);
    if (answered) return true;
  }
  return false;
}
