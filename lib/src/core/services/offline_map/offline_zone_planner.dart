import 'dart:math' as math;

import 'package:flutter/foundation.dart';

// Mapas sin conexión · lógica pura (archivo nuevo).
//
// Decide QUÉ zonas guardar y cuándo; no sabe nada de MapLibre ni de pantallas.
// Una "zona" es un cuadrado alrededor de la persona, con [OfflineZoneRules.radiusKm]
// de distancia del centro a cada lado.

/// Valores que mandan en el guardado de mapas sin conexión. Se cambian aquí.
class OfflineZoneRules {
  const OfflineZoneRules._();

  /// Distancia del centro a cada borde de la zona, en km (zona de 10 × 10 km).
  static const double radiusKm = 5;

  /// Se guarda una zona nueva cuando la persona está a menos de esta distancia
  /// del borde de la zona guardada más cercana (la mitad del radio), para que
  /// la siguiente ya esté lista antes de salirse de la anterior.
  static const double refreshMarginKm = 2.5;

  /// Zonas que se conservan; al guardar una nueva se borran las más viejas.
  static const int maxZones = 6;

  /// Zooms de la zona (escala de MapLibre). La fuente llega a 14 y de ahí se
  /// agranda, así que más zoom no baja más datos.
  static const double minZoom = 10;
  static const double maxZoom = 16;

  /// Una zona más vieja que esto se revalida (los datos de OpenStreetMap
  /// cambian) la próxima vez que se necesite.
  static const Duration staleAfter = Duration(days: 30);

  /// Cada cuánto, como mínimo, se revisa en automático si hace falta una zona.
  static const Duration autoCheckInterval = Duration(minutes: 1);

  /// Tras un fallo de descarga automática no se vuelve a intentar antes de esto.
  static const Duration autoRetryAfterFailure = Duration(minutes: 5);

  /// Una zona manual de este lugar guardada hace menos que esto se considera
  /// reciente: el botón avisa "ya está guardada" en lugar de bajarla otra vez.
  static const Duration freshFor = Duration(hours: 12);
}

/// Rectángulo en grados.
@immutable
class ZoneBounds {
  const ZoneBounds({
    required this.west,
    required this.south,
    required this.east,
    required this.north,
  });

  final double west;
  final double south;
  final double east;
  final double north;

  @override
  bool operator ==(Object other) =>
      other is ZoneBounds &&
      other.west == west &&
      other.south == south &&
      other.east == east &&
      other.north == north;

  @override
  int get hashCode => Object.hash(west, south, east, north);

  @override
  String toString() => 'ZoneBounds(w: $west, s: $south, e: $east, n: $north)';
}

/// Una zona ya guardada en el teléfono.
@immutable
class SavedZone {
  const SavedZone({
    required this.id,
    required this.centerLat,
    required this.centerLng,
    required this.radiusKm,
    required this.savedAt,
    this.bytes = 0,
  });

  final int id;
  final double centerLat;
  final double centerLng;
  final double radiusKm;
  final DateTime savedAt;

  /// Espacio que ocupa, en bytes (0 si no se conoce).
  final int bytes;

  @override
  bool operator ==(Object other) =>
      other is SavedZone &&
      other.id == id &&
      other.centerLat == centerLat &&
      other.centerLng == centerLng &&
      other.radiusKm == radiusKm &&
      other.savedAt == savedAt &&
      other.bytes == bytes;

  @override
  int get hashCode =>
      Object.hash(id, centerLat, centerLng, radiusKm, savedAt, bytes);

  @override
  String toString() => 'SavedZone(#$id, $centerLat, $centerLng, ${radiusKm}km)';
}

class OfflineZonePlanner {
  const OfflineZonePlanner._();

  static const double _kmPerDegreeLat = 111.32;

  /// Cuadrado de [radiusKm] alrededor del punto.
  static ZoneBounds boundsAround(
    double lat,
    double lng, {
    double radiusKm = OfflineZoneRules.radiusKm,
  }) {
    final dLat = radiusKm / _kmPerDegreeLat;
    final dLng = radiusKm / (_kmPerDegreeLat * _cosLat(lat));
    return ZoneBounds(
      west: lng - dLng,
      south: lat - dLat,
      east: lng + dLng,
      north: lat + dLat,
    );
  }

  /// true si el punto está dentro de la zona, al menos [marginKm] adentro de
  /// cada borde.
  static bool covers(
    SavedZone zone,
    double lat,
    double lng, {
    double marginKm = 0,
  }) {
    final northSouth = (lat - zone.centerLat).abs() * _kmPerDegreeLat;
    final eastWest =
        (lng - zone.centerLng).abs() * _kmPerDegreeLat * _cosLat(zone.centerLat);
    final limit = zone.radiusKm - marginKm;
    return northSouth <= limit && eastWest <= limit;
  }

  /// true si alguna zona guardada cubre el punto (sin margen).
  static bool isCovered(List<SavedZone> zones, double lat, double lng) =>
      zones.any((zone) => covers(zone, lat, lng));

  /// true si hace falta guardar una zona nueva: ninguna cubre el punto con el
  /// margen [OfflineZoneRules.refreshMarginKm] de sobra.
  static bool needsZone(List<SavedZone> zones, double lat, double lng) =>
      !zones.any(
        (zone) => covers(
          zone,
          lat,
          lng,
          marginKm: OfflineZoneRules.refreshMarginKm,
        ),
      );

  /// Zonas que hay que borrar para que, sumando una nueva, no se pase de
  /// [maxZones]: las más viejas primero.
  static List<SavedZone> toPrune(
    List<SavedZone> zones, {
    int maxZones = OfflineZoneRules.maxZones,
  }) {
    final keep = math.max(0, maxZones - 1);
    if (zones.length <= keep) return const [];
    final oldestFirst = [...zones]
      ..sort((a, b) => a.savedAt.compareTo(b.savedAt));
    return oldestFirst.sublist(0, zones.length - keep);
  }

  /// Zona guardada hace tiempo: sus datos se revalidan.
  static bool isStale(SavedZone zone, DateTime now) =>
      now.difference(zone.savedAt) > OfflineZoneRules.staleAfter;

  /// Zona que cubre el punto y se guardó hace menos de
  /// [OfflineZoneRules.freshFor] (para no bajar lo mismo otra vez).
  static bool hasFreshZone(
    List<SavedZone> zones,
    double lat,
    double lng,
    DateTime now,
  ) => zones.any(
    (zone) =>
        covers(zone, lat, lng, marginKm: OfflineZoneRules.refreshMarginKm) &&
        now.difference(zone.savedAt) < OfflineZoneRules.freshFor,
  );

  /// Espacio total de las zonas, en bytes.
  static int totalBytes(List<SavedZone> zones) =>
      zones.fold(0, (sum, zone) => sum + zone.bytes);

  static double _cosLat(double lat) =>
      math.max(0.01, math.cos(lat * math.pi / 180));
}
