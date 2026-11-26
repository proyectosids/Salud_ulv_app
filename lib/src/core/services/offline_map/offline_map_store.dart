import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:maplibre/maplibre.dart' as ml;
import 'package:salud_ulv_app/src/core/services/offline_map/offline_zone_planner.dart';

// Mapas sin conexión · almacenamiento (archivo nuevo).
//
// [OfflineMapStore] es lo que el resto de la app conoce; [MaplibreOfflineMapStore]
// lo cumple con el gestor offline de MapLibre (base de datos nativa), que
// descarga las teselas, los textos y los iconos del estilo sin necesitar un
// mapa en pantalla. Lo que baja es el estilo vectorial de OpenFreeMap, que
// permite descargar (las teselas de OpenStreetMap o de Esri no).

/// El guardado falló y la causa se puede explicar a la persona.
class OfflineMapException implements Exception {
  const OfflineMapException(this.message);
  final String message;

  @override
  String toString() => 'OfflineMapException($message)';
}

abstract class OfflineMapStore {
  /// false en plataformas donde no se pueden guardar mapas (se oculta todo).
  Future<bool> get isSupported;

  /// Zonas guardadas, con su espacio.
  Future<List<SavedZone>> zones();

  /// Descarga una zona. [onProgress] recibe de 0 a 1. Termina cuando la zona
  /// está completa; lanza [OfflineMapException] si no se pudo.
  Future<SavedZone> download(
    ZoneBounds bounds, {
    required double centerLat,
    required double centerLng,
    required DateTime now,
    void Function(double progress)? onProgress,
  });

  Future<void> delete(int id);

  /// Marca la zona para revalidarse (se vuelve a pedir lo que cambió).
  Future<void> invalidate(int id);
}

class MaplibreOfflineMapStore implements OfflineMapStore {
  MaplibreOfflineMapStore({required this.styleUrl});

  /// Estilo cuyas fuentes se guardan (el mismo que dibujan los 3D planos).
  final String styleUrl;

  static const String _kind = 'salud-ulv-zone';

  Future<ml.OfflineManager?>? _opening;

  @override
  Future<bool> get isSupported async => (await _open()) != null;

  Future<ml.OfflineManager?> _open() {
    return _opening ??= () async {
      try {
        if (kIsWeb || !ml.OfflineManager.isSupported) return null;
        return await ml.OfflineManager.createInstance();
      } catch (error) {
        // Un motor nativo que no arranca nunca debe tumbar la pantalla.
        debugPrint('Mapas sin conexión no disponibles: $error');
        return null;
      }
    }();
  }

  @override
  Future<List<SavedZone>> zones() async {
    final manager = await _open();
    if (manager == null) return const [];

    final zones = <SavedZone>[];
    for (final region in await manager.listOfflineRegions()) {
      final zone = _zoneOf(region);
      if (zone == null) continue;
      var bytes = 0;
      try {
        bytes = (await manager.getRegionStatus(
          regionId: region.id,
        )).completedResourceSize;
      } catch (_) {
        // sin tamaño: se muestra 0
      }
      zones.add(
        SavedZone(
          id: zone.id,
          centerLat: zone.centerLat,
          centerLng: zone.centerLng,
          radiusKm: zone.radiusKm,
          savedAt: zone.savedAt,
          bytes: bytes,
        ),
      );
    }
    return zones;
  }

  SavedZone? _zoneOf(ml.OfflineRegion region) {
    final meta = region.metadata;
    if (meta['kind'] != _kind) return null;
    final lat = meta['lat'];
    final lng = meta['lng'];
    final radius = meta['radiusKm'];
    final savedAt = DateTime.tryParse('${meta['savedAt']}');
    if (lat is! num || lng is! num || radius is! num || savedAt == null) {
      return null;
    }
    return SavedZone(
      id: region.id,
      centerLat: lat.toDouble(),
      centerLng: lng.toDouble(),
      radiusKm: radius.toDouble(),
      savedAt: savedAt,
    );
  }

  @override
  Future<SavedZone> download(
    ZoneBounds bounds, {
    required double centerLat,
    required double centerLng,
    required DateTime now,
    void Function(double progress)? onProgress,
  }) async {
    final manager = await _open();
    if (manager == null) {
      throw const OfflineMapException(
        'Este dispositivo no puede guardar mapas sin conexión.',
      );
    }

    final definition = ml.OfflineTilePyramidRegionDefinition(
      bounds: ml.GeoBox(
        west: bounds.west,
        south: bounds.south,
        east: bounds.east,
        north: bounds.north,
      ),
      styleUrl: styleUrl,
      minZoom: OfflineZoneRules.minZoom,
      maxZoom: OfflineZoneRules.maxZoom,
      pixelRatio: 2,
    );

    final done = Completer<ml.DownloadProgress>();
    ml.DownloadProgress? last;
    final subscription = manager
        .downloadRegion(
          definition: definition,
          metadata: {
            'kind': _kind,
            'lat': centerLat,
            'lng': centerLng,
            'radiusKm': OfflineZoneRules.radiusKm,
            'savedAt': now.toUtc().toIso8601String(),
          },
        )
        .listen(
          (progress) {
            last = progress;
            final value = progress.progress;
            if (value != null) onProgress?.call(value.clamp(0.0, 1.0));
            if (progress.downloadCompleted && !done.isCompleted) {
              done.complete(progress);
            }
          },
          onError: (Object error) {
            // Un recurso suelto que no baja se reintenta solo: no es el fin.
            if (error is ml.OfflineResourceException) {
              debugPrint('Mapa sin conexión: recurso reintentado ($error)');
              return;
            }
            if (!done.isCompleted) {
              done.completeError(
                OfflineMapException(
                  error is ml.OfflineTileCountLimitException
                      ? 'La zona es demasiado grande.'
                      : 'No se pudo descargar el mapa.',
                ),
              );
            }
          },
          onDone: () {
            if (done.isCompleted) return;
            final progress = last;
            if (progress != null && progress.downloadCompleted) {
              done.complete(progress);
            } else {
              done.completeError(
                const OfflineMapException(
                  'La descarga del mapa se interrumpió.',
                ),
              );
            }
          },
        );

    try {
      final result = await done.future;
      return SavedZone(
        id: result.region.id,
        centerLat: centerLat,
        centerLng: centerLng,
        radiusKm: OfflineZoneRules.radiusKm,
        savedAt: now,
        bytes: result.status.completedResourceSize,
      );
    } finally {
      await subscription.cancel();
    }
  }

  @override
  Future<void> delete(int id) async {
    final manager = await _open();
    if (manager == null) return;
    await manager.deleteRegion(regionId: id);
  }

  @override
  Future<void> invalidate(int id) async {
    final manager = await _open();
    if (manager == null) return;
    await manager.invalidateRegion(regionId: id);
  }
}
