// AVISO DE "SIN CONEXIÓN" EN EL MAPA PLANO (archivo nuevo)
//
// Las teselas que no bajan se dibujan transparentes (así no hay errores), pero
// el mapa quedaba en blanco sin explicación. Aquí se observan las peticiones de
// teselas y, si el servidor no responde, se muestra un aviso con "Reintentar".
// Cuando vuelve la conexión el aviso se quita y las teselas se piden de nuevo.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart';
import 'package:http/retry.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/map_error_handling.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';

/// Estado de la conexión de un mapa plano con su servidor de teselas.
class TileConnection extends ChangeNotifier {
  TileConnection({
    Client? inner,
    Future<bool> Function(String host)? isReachable,
  }) : _inner = inner ?? RetryClient(Client()),
       _isReachable = isReachable ?? canReachHost;

  /// Cada cuánto se vuelve a comprobar el servidor mientras no responde.
  static const Duration recheckEvery = Duration(seconds: 10);

  final Client _inner;
  final Future<bool> Function(String host) _isReachable;
  final StreamController<void> _reset = StreamController<void>.broadcast();

  late final MapConnectionMonitor _monitor = MapConnectionMonitor(
    onLost: _goOffline,
    isReachable: () => _isReachable(_failedHost),
  );

  Timer? _recheck;
  String _failedHost = '';
  bool _offline = false;
  bool _checking = false;
  bool _disposed = false;

  /// El cliente con el que las capas de teselas deben pedirlas.
  late final Client client = _ObservedClient(_inner, this);

  /// Para `TileLayer.reset`: vuelve a pedir las teselas.
  late final Stream<void> reset = _reset.stream;

  bool get offline => _offline;

  /// Hay una comprobación en curso.
  bool get checking => _checking;

  void reportFailure(String host) {
    if (_disposed || _offline) return;
    _failedHost = host;
    unawaited(_monitor.reportError());
  }

  void reportSuccess(String host) {
    // Solo cuenta el servidor que falló: otro que responda no basta.
    if (!_disposed && _offline && host == _failedHost) _goOnline();
  }

  /// Comprueba ahora; si el servidor responde, quita el aviso.
  Future<void> retry() async {
    if (_disposed || !_offline || _checking) return;
    _checking = true;
    notifyListeners();

    var reachable = false;
    try {
      reachable = await _isReachable(_failedHost);
    } catch (error) {
      debugPrint('Mapa: no se pudo comprobar la conexión ($error)');
    }

    if (_disposed) return;
    _checking = false;
    if (reachable && _offline) {
      _goOnline();
    } else {
      notifyListeners();
    }
  }

  void _goOffline() {
    if (_disposed) return;
    _offline = true;
    _recheck ??= Timer.periodic(recheckEvery, (_) => retry());
    notifyListeners();
  }

  void _goOnline() {
    _offline = false;
    _recheck?.cancel();
    _recheck = null;
    notifyListeners();
    _reset.add(null);
  }

  @override
  void dispose() {
    _disposed = true;
    _monitor.dispose();
    _recheck?.cancel();
    _reset.close();
    _inner.close();
    super.dispose();
  }
}

/// Pide con [_inner] y le cuenta a [_connection] cómo fue.
class _ObservedClient extends BaseClient {
  _ObservedClient(this._inner, this._connection);

  final Client _inner;
  final TileConnection _connection;

  @override
  Future<StreamedResponse> send(BaseRequest request) async {
    try {
      final response = await _inner.send(request);
      _connection.reportSuccess(request.url.host);
      return response;
    } on RequestAbortedException {
      // El mapa se movió y ya no la quiere: no es un fallo de red.
      rethrow;
    } catch (_) {
      _connection.reportFailure(request.url.host);
      rethrow;
    }
  }
}

/// Da a un mapa su [TileConnection] mientras esté en pantalla.
class MapConnectionScope extends StatefulWidget {
  const MapConnectionScope({super.key, required this.builder, this.create});

  final Widget Function(BuildContext context, TileConnection connection)
  builder;

  /// Solo para pruebas.
  final TileConnection Function()? create;

  @override
  State<MapConnectionScope> createState() => _MapConnectionScopeState();
}

class _MapConnectionScopeState extends State<MapConnectionScope> {
  late final TileConnection _connection =
      widget.create?.call() ?? TileConnection();

  @override
  void dispose() {
    _connection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _connection);
}

/// El aviso; no ocupa nada mientras haya conexión. Va encima del mapa.
class MapOfflineNotice extends StatelessWidget {
  const MapOfflineNotice({
    super.key,
    required this.connection,
    this.showRetry = true,
    this.bottomPadding = 0,
  });

  static const String message = 'Sin conexión: el mapa puede verse incompleto';

  final TileConnection connection;

  /// false en mapas que no reciben toques (la miniatura de la ruta).
  final bool showRetry;

  /// Lo que la pantalla tiene abajo, para que no tape el aviso.
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: connection,
      builder: (context, _) {
        if (!connection.offline) return const SizedBox.shrink();

        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final accent =
            theme.extension<AppColors>()?.softTitle ?? scheme.onSurface;

        return Align(
          alignment: Alignment.bottomCenter,
          // El hueco de abajo queda libre para el crédito del mapa, que además
          // respeta el área segura del teléfono.
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomPadding),
            child: SafeArea(
              minimum: const EdgeInsets.all(12),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 44),
                child: Semantics(
                  liveRegion: true,
                  child: Material(
                    elevation: 4,
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        14,
                        8,
                        showRetry ? 6 : 14,
                        8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.cloud_off_outlined,
                            size: 20,
                            color: accent,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              message,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                          if (showRetry) ...[
                            const SizedBox(width: 4),
                            TextButton(
                              onPressed: connection.checking
                                  ? null
                                  : connection.retry,
                              style: TextButton.styleFrom(
                                foregroundColor: accent,
                              ),
                              child: Text(
                                connection.checking
                                    ? 'Probando…'
                                    : 'Reintentar',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
