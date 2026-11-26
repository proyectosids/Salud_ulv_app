import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/services/offline_map/offline_map_store.dart';
import 'package:salud_ulv_app/src/core/services/offline_map/offline_zone_planner.dart';

// Mapas sin conexión · estado (archivo nuevo).
//
// Un solo cubit para toda la app: la pantalla de tracking pide guardar la zona
// (sola o con el botón) y se entera de si hay conexión; Perfil muestra el
// espacio y borra. La lógica de QUÉ guardar vive en OfflineZonePlanner.

/// Cómo se sabe si hay conexión (separado para poder probarlo).
abstract class ConnectivityProbe {
  Future<bool> isOnline();
  Stream<bool> get changes;
}

class ConnectivityPlusProbe implements ConnectivityProbe {
  ConnectivityPlusProbe([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  static bool _online(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);

  @override
  Future<bool> isOnline() async =>
      _online(await _connectivity.checkConnectivity());

  @override
  Stream<bool> get changes =>
      _connectivity.onConnectivityChanged.map(_online).distinct();
}

enum OfflineMapPhase { idle, downloading }

/// Aviso de una sola vez para la pantalla (se compara por [OfflineMapState.noticeId]).
enum OfflineMapNotice {
  none,
  saved,
  alreadySaved,
  needsConnection,
  needsLocation,
  failed,
  deleted,
}

@immutable
class OfflineMapState {
  const OfflineMapState({
    this.supported = false,
    this.online = true,
    this.phase = OfflineMapPhase.idle,
    this.progress,
    this.zones = const [],
    this.notice = OfflineMapNotice.none,
    this.noticeId = 0,
    this.noticeBytes = 0,
  });

  /// false si el teléfono no puede guardar mapas: se oculta todo lo relacionado.
  final bool supported;
  final bool online;
  final OfflineMapPhase phase;

  /// De 0 a 1 mientras baja una zona (null si no se sabe).
  final double? progress;
  final List<SavedZone> zones;

  final OfflineMapNotice notice;
  final int noticeId;

  /// Tamaño de la zona recién guardada (para el aviso).
  final int noticeBytes;

  bool get downloading => phase == OfflineMapPhase.downloading;
  int get totalBytes => OfflineZonePlanner.totalBytes(zones);

  /// true si hay una zona guardada que cubre el punto.
  bool covers(double lat, double lng) =>
      OfflineZonePlanner.isCovered(zones, lat, lng);

  OfflineMapState copyWith({
    bool? supported,
    bool? online,
    OfflineMapPhase? phase,
    double? progress,
    bool clearProgress = false,
    List<SavedZone>? zones,
    OfflineMapNotice? notice,
    int? noticeBytes,
  }) {
    final newNotice = notice != null;
    return OfflineMapState(
      supported: supported ?? this.supported,
      online: online ?? this.online,
      phase: phase ?? this.phase,
      progress: clearProgress ? null : progress ?? this.progress,
      zones: zones ?? this.zones,
      notice: notice ?? this.notice,
      noticeId: newNotice ? noticeId + 1 : noticeId,
      noticeBytes: noticeBytes ?? this.noticeBytes,
    );
  }
}

class OfflineMapCubit extends Cubit<OfflineMapState> {
  OfflineMapCubit({
    required this.store,
    required this.connectivity,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(const OfflineMapState());

  final OfflineMapStore store;
  final ConnectivityProbe connectivity;
  final DateTime Function() _clock;

  StreamSubscription<bool>? _connectivitySubscription;
  DateTime? _lastAutoCheck;
  DateTime? _lastAutoFailure;
  bool _started = false;

  /// Lee las zonas guardadas y empieza a seguir la conexión. Se llama una vez.
  Future<void> start() async {
    if (_started) return;
    _started = true;

    bool supported;
    try {
      supported = await store.isSupported;
    } catch (_) {
      supported = false;
    }
    if (isClosed) return;
    emit(state.copyWith(supported: supported));
    if (!supported) return;

    bool online;
    try {
      online = await connectivity.isOnline();
    } catch (_) {
      online = true; // ante la duda se intenta
    }
    if (isClosed) return;
    emit(state.copyWith(online: online));

    _connectivitySubscription = connectivity.changes.listen((online) {
      if (!isClosed) emit(state.copyWith(online: online));
    });

    await _refreshZones();
    await _revalidateStale();
  }

  Future<void> _refreshZones() async {
    try {
      final zones = await store.zones();
      if (!isClosed) emit(state.copyWith(zones: zones));
    } catch (error) {
      debugPrint('Mapas sin conexión: no se pudieron leer las zonas ($error)');
    }
  }

  Future<void> _revalidateStale() async {
    final now = _clock();
    for (final zone in state.zones) {
      if (!OfflineZonePlanner.isStale(zone, now)) continue;
      try {
        await store.invalidate(zone.id);
      } catch (_) {}
    }
  }

  /// La persona está en este punto. Si hay conexión y ninguna zona cubre el
  /// punto con margen, guarda una zona nueva en automático. Se revisa como
  /// máximo una vez por [OfflineZoneRules.autoCheckInterval] salvo [force]
  /// (p. ej. al iniciar una actividad), y no se insiste tras un fallo.
  Future<void> onPosition(double lat, double lng, {bool force = false}) async {
    if (!state.supported || !state.online || state.downloading) return;

    final now = _clock();
    final lastCheck = _lastAutoCheck;
    if (!force &&
        lastCheck != null &&
        now.difference(lastCheck) < OfflineZoneRules.autoCheckInterval) {
      return;
    }
    _lastAutoCheck = now;

    final failure = _lastAutoFailure;
    if (failure != null &&
        now.difference(failure) < OfflineZoneRules.autoRetryAfterFailure) {
      return;
    }
    if (!OfflineZonePlanner.needsZone(state.zones, lat, lng)) return;

    await _download(lat, lng, manual: false);
  }

  /// Botón "Guardar esta zona".
  Future<void> saveZoneHere(double? lat, double? lng) async {
    if (!state.supported || state.downloading) return;
    if (lat == null || lng == null) {
      _notify(OfflineMapNotice.needsLocation);
      return;
    }
    if (!state.online) {
      _notify(OfflineMapNotice.needsConnection);
      return;
    }
    if (OfflineZonePlanner.hasFreshZone(state.zones, lat, lng, _clock())) {
      _notify(OfflineMapNotice.alreadySaved);
      return;
    }
    await _download(lat, lng, manual: true);
  }

  Future<void> _download(
    double lat,
    double lng, {
    required bool manual,
  }) async {
    emit(state.copyWith(phase: OfflineMapPhase.downloading, progress: 0));

    try {
      final zone = await store.download(
        OfflineZonePlanner.boundsAround(lat, lng),
        centerLat: lat,
        centerLng: lng,
        now: _clock(),
        onProgress: (progress) {
          if (!isClosed) emit(state.copyWith(progress: progress));
        },
      );

      // Se conservan las más recientes: las viejas se borran.
      final before = await store.zones();
      // (la lista ya incluye la nueva: toPrune cuenta una más que el tope)
      for (final old in OfflineZonePlanner.toPrune(
        before.where((z) => z.id != zone.id).toList()..add(zone),
        maxZones: OfflineZoneRules.maxZones + 1,
      )) {
        if (old.id == zone.id) continue;
        try {
          await store.delete(old.id);
        } catch (_) {}
      }

      _lastAutoFailure = null;
      await _refreshZones();
      if (isClosed) return;
      emit(
        state.copyWith(
          phase: OfflineMapPhase.idle,
          clearProgress: true,
          // Lo guardado en automático no interrumpe con un aviso.
          notice: manual ? OfflineMapNotice.saved : null,
          noticeBytes: zone.bytes,
        ),
      );
    } catch (error) {
      debugPrint('Mapas sin conexión: no se pudo guardar la zona ($error)');
      if (!manual) _lastAutoFailure = _clock();
      if (isClosed) return;
      emit(
        state.copyWith(
          phase: OfflineMapPhase.idle,
          clearProgress: true,
          notice: manual ? OfflineMapNotice.failed : null,
        ),
      );
    }
  }

  /// Borra todas las zonas guardadas (Perfil).
  Future<void> deleteAll() async {
    for (final zone in [...state.zones]) {
      try {
        await store.delete(zone.id);
      } catch (_) {}
    }
    await _refreshZones();
    if (!isClosed) _notify(OfflineMapNotice.deleted);
  }

  void _notify(OfflineMapNotice notice) =>
      emit(state.copyWith(notice: notice));

  @override
  Future<void> close() async {
    await _connectivitySubscription?.cancel();
    return super.close();
  }
}
