import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_map_location_marker/flutter_map_location_marker.dart'
    show LocationMarkerPosition;
import 'package:latlong2/latlong.dart';
import 'package:rxdart/rxdart.dart';

// Seguimiento del usuario en el mapa de la pantalla de tracking (archivo nuevo).
//
// Qué resuelve:
//  • El registro de la actividad entrega una ubicación nueva cada segundo. Si
//    el mapa se movía con cada una, el marcador y la cámara daban saltos.
//    [TrackingMapFollower] recibe esas ubicaciones SIN alterarlas (siguen
//    siendo las de cada segundo; esto no toca lo que se guarda) y entre una y
//    otra desliza el marcador, la punta de la ruta y la cámara, calculando una
//    posición intermedia cada [tickInterval] (250 ms).
//  • Sigue al usuario mientras haya una actividad. Si la persona toca el mapa
//    (arrastrar, acercar o alejar), el seguimiento se suspende y, tras
//    [refollowDelay] (5 s) sin tocarlo, vuelve a enfocarla conservando el zoom
//    que dejó.
//
// No depende de widgets: solo expone flujos y notificadores, así que se prueba
// sin pantalla. El mapa los consume en MapWidget (shared/widgets/map.dart).
class TrackingMapFollower {
  TrackingMapFollower({
    this.tickInterval = const Duration(milliseconds: 250),
    this.refollowDelay = const Duration(seconds: 5),
    this.defaultGlide = const Duration(seconds: 1),
    this.minGlide = const Duration(milliseconds: 500),
    this.maxGlide = const Duration(seconds: 2),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Cada cuánto se calcula una posición intermedia.
  final Duration tickInterval;

  /// Tiempo sin tocar el mapa tras el cual vuelve a enfocar al usuario.
  final Duration refollowDelay;

  /// Duración del deslizamiento cuando todavía no se conoce el ritmo de las
  /// ubicaciones (la primera).
  final Duration defaultGlide;

  /// Límites de la duración del deslizamiento. Se usa el tiempo real entre las
  /// dos últimas ubicaciones, para que el marcador llegue justo cuando se
  /// espera la siguiente.
  final Duration minGlide;
  final Duration maxGlide;

  final DateTime Function() _clock;

  /// true = la cámara sigue al usuario; false = la persona movió el mapa y se
  /// espera [refollowDelay] para volver a enfocarla.
  final ValueNotifier<bool> following = ValueNotifier<bool>(false);

  /// Último tramo de la ruta, de la penúltima ubicación a la posición
  /// intermedia actual. Vacío mientras no haya dos ubicaciones. El mapa lo
  /// dibuja con el mismo estilo que la ruta, así la punta avanza con el
  /// marcador en lugar de saltar cada segundo.
  final ValueNotifier<List<LatLng>> liveSegment = ValueNotifier<List<LatLng>>(
    const [],
  );

  final StreamController<double?> _alignRequests =
      StreamController<double?>.broadcast();

  BehaviorSubject<LocationMarkerPosition?>? _positions;
  Timer? _ticker;
  Timer? _refollowTimer;

  bool _active = false;
  LatLng? _from;
  LatLng? _to;
  LatLng? _displayed;
  DateTime? _lastFixAt;
  DateTime _glideStartedAt = DateTime.fromMillisecondsSinceEpoch(0);
  Duration _glideDuration = Duration.zero;

  /// true mientras dura una actividad (entre [start] y [stop]).
  bool get isActive => _active;

  /// Posición que se está mostrando (la intermedia, no la última ubicación).
  LatLng? get displayed => _displayed;

  /// Posiciones para el marcador, una por [tickInterval] mientras se desliza.
  /// Repite la última a quien se suscribe tarde. Null si no hay actividad:
  /// entonces el mapa usa el marcador normal.
  Stream<LocationMarkerPosition?>? get positions => _positions?.stream;

  /// Pide alinear la cámara con el marcador (el valor es el zoom; null conserva
  /// el actual).
  Stream<double?> get alignRequests => _alignRequests.stream;

  /// Empieza una actividad. [from] es la ubicación conocida (si la hay) para
  /// que el marcador no empiece vacío.
  void start({LatLng? from}) {
    stop();
    _active = true;
    _positions = from == null
        ? BehaviorSubject<LocationMarkerPosition?>()
        : BehaviorSubject<LocationMarkerPosition?>.seeded(_markerAt(from));
    _displayed = from;
    following.value = true;
  }

  /// Termina la actividad: apaga temporizadores y deja el mapa libre.
  void stop() {
    _ticker?.cancel();
    _ticker = null;
    _refollowTimer?.cancel();
    _refollowTimer = null;
    final positions = _positions;
    _positions = null;
    if (positions != null) unawaited(positions.close());

    _active = false;
    _from = null;
    _to = null;
    _displayed = null;
    _lastFixAt = null;
    following.value = false;
    liveSegment.value = const [];
  }

  /// Llegó una ubicación nueva del registro de la actividad.
  ///
  /// El marcador no salta a ella: parte de la ubicación anterior y se desliza
  /// hasta esta en lo que tarda en llegar la siguiente.
  void onFix(LatLng fix, {DateTime? at}) {
    if (!_active) return;
    final now = at ?? _clock();

    final target = _to;
    if (target == null) {
      // Primera ubicación: no hay de dónde deslizar.
      _from = _to = _displayed = fix;
      _lastFixAt = now;
      _publish(fix);
      return;
    }
    if (fix == target) return;

    final lastFixAt = _lastFixAt;
    final elapsedSinceLast = lastFixAt == null
        ? defaultGlide
        : now.difference(lastFixAt);

    _from = target;
    _to = fix;
    _lastFixAt = now;
    _glideStartedAt = now;
    _glideDuration = _clampGlide(elapsedSinceLast);
    _displayed = target;
    liveSegment.value = [target, target];
    _ensureTicker();
  }

  /// Calcula la posición intermedia en [at]. Lo llama el temporizador cada
  /// [tickInterval]; es público para poder probarlo con tiempos controlados.
  @visibleForTesting
  void tick(DateTime at) => _advance(at);

  /// La persona tocó el mapa: se suspende el seguimiento y, tras
  /// [refollowDelay] sin más toques, vuelve a enfocarla.
  void userInteracted() {
    if (!_active) return;
    if (following.value) following.value = false;
    _refollowTimer?.cancel();
    _refollowTimer = Timer(refollowDelay, recenter);
  }

  /// Vuelve a seguir al usuario ya (botón de "mi ubicación" o fin de la
  /// espera). Conserva el zoom que tenga el mapa.
  ///
  /// CAMBIO (mapas 3D): [zoom] es opcional (null = conserva el zoom, como
  /// antes). Se usa al volver de un mapa 3D a uno plano en plena actividad: el
  /// mapa plano nace alejado y mover su cámara a mano lo pisaría la animación
  /// de la capa de ubicación; pidiéndole el zoom por este canal sí lo respeta.
  void recenter({double? zoom}) {
    if (!_active) return;
    _refollowTimer?.cancel();
    _refollowTimer = null;
    following.value = true;
    _alignRequests.add(zoom);
  }

  void dispose() {
    stop();
    unawaited(_alignRequests.close());
    following.dispose();
    liveSegment.dispose();
  }

  // ───────── internos ─────────

  Duration _clampGlide(Duration value) {
    if (value < minGlide) return minGlide;
    if (value > maxGlide) return maxGlide;
    return value;
  }

  void _ensureTicker() {
    _ticker ??= Timer.periodic(tickInterval, (_) => _advance(_clock()));
  }

  void _advance(DateTime at) {
    final from = _from;
    final to = _to;
    if (!_active || from == null || to == null) return;

    final total = _glideDuration.inMicroseconds;
    final elapsed = at.difference(_glideStartedAt).inMicroseconds;
    final progress = total <= 0 ? 1.0 : (elapsed / total).clamp(0.0, 1.0);

    final point = LatLng(
      from.latitude + (to.latitude - from.latitude) * progress,
      from.longitude + (to.longitude - from.longitude) * progress,
    );
    _displayed = point;
    liveSegment.value = [from, point];
    _publish(point);

    if (progress >= 1) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _publish(LatLng point) {
    final positions = _positions;
    if (positions == null || positions.isClosed) return;
    positions.add(_markerAt(point));
  }

  // Precisión 0: el círculo de precisión del GPS no se dibuja; el marcador
  // solo marca dónde va el usuario.
  LocationMarkerPosition _markerAt(LatLng point) => LocationMarkerPosition(
    latitude: point.latitude,
    longitude: point.longitude,
    accuracy: 0,
  );
}
