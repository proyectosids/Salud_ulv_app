import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/services/offline_map/offline_zone_planner.dart';

// Cuándo se guarda una zona de mapa sin conexión y cuáles se borran.

SavedZone zone(
  int id, {
  double lat = 20.0,
  double lng = -103.0,
  DateTime? at,
  int bytes = 1000,
}) => SavedZone(
  id: id,
  centerLat: lat,
  centerLng: lng,
  radiusKm: OfflineZoneRules.radiusKm,
  savedAt: at ?? DateTime(2026, 11, 25),
  bytes: bytes,
);

/// Grados de latitud que son [km] kilómetros.
double lat(double km) => km / 111.32;

void main() {
  group('Reglas acordadas', () {
    test('5 km de radio, margen de la mitad, 6 zonas', () {
      expect(OfflineZoneRules.radiusKm, 5);
      expect(OfflineZoneRules.refreshMarginKm, OfflineZoneRules.radiusKm / 2);
      expect(OfflineZoneRules.maxZones, 6);
    });
  });

  group('boundsAround', () {
    test('es un cuadrado de ~10 km de lado centrado en el punto', () {
      final b = OfflineZonePlanner.boundsAround(20, -103);

      expect((b.north - b.south) * 111.32, closeTo(10, 0.01));
      expect((b.north + b.south) / 2, closeTo(20, 1e-9));
      expect((b.east + b.west) / 2, closeTo(-103, 1e-9));
      // En longitud, 10 km son más grados que en latitud (cos 20° < 1).
      expect(b.east - b.west, greaterThan(b.north - b.south));
    });

    test('lejos del ecuador los grados de longitud se ensanchan', () {
      final equator = OfflineZonePlanner.boundsAround(0, 0);
      final far = OfflineZonePlanner.boundsAround(60, 0);

      expect(far.east - far.west, closeTo((equator.east - equator.west) * 2, 0.01));
    });

    test('cerca de los polos no se divide entre cero', () {
      final b = OfflineZonePlanner.boundsAround(90, 0);

      expect(b.east.isFinite, isTrue);
      expect(b.west.isFinite, isTrue);
    });
  });

  group('covers', () {
    final z = zone(1);

    test('el centro y los puntos dentro del radio', () {
      expect(OfflineZonePlanner.covers(z, 20, -103), isTrue);
      expect(OfflineZonePlanner.covers(z, 20 + lat(4.9), -103), isTrue);
      expect(OfflineZonePlanner.covers(z, 20 - lat(4.9), -103), isTrue);
    });

    test('fuera del radio no', () {
      expect(OfflineZonePlanner.covers(z, 20 + lat(5.1), -103), isFalse);
      expect(OfflineZonePlanner.covers(z, 20, -103 + 0.6), isFalse);
    });

    test('es un cuadrado: la esquina cuenta aunque pase de 5 km en diagonal', () {
      final corner = 20 + lat(4.9);
      final cornerLng = -103 + 4.9 / (111.32 * 0.9397); // cos 20°

      expect(OfflineZonePlanner.covers(z, corner, cornerLng), isTrue);
    });

    test('con margen exige estar más adentro', () {
      final point = 20 + lat(2.9); // a 2.1 km del borde
      expect(OfflineZonePlanner.covers(z, point, -103, marginKm: 2), isTrue);
      expect(OfflineZonePlanner.covers(z, point, -103, marginKm: 2.5), isFalse);
    });
  });

  group('needsZone', () {
    test('sin zonas hace falta', () {
      expect(OfflineZonePlanner.needsZone(const [], 20, -103), isTrue);
    });

    test('en medio de una zona no hace falta', () {
      expect(OfflineZonePlanner.needsZone([zone(1)], 20, -103), isFalse);
    });

    test('a menos de 2.5 km del borde (más de 2.5 del centro) hace falta otra', () {
      expect(
        OfflineZonePlanner.needsZone([zone(1)], 20 + lat(2.4), -103),
        isFalse, // a 2.6 km del borde
      );
      expect(
        OfflineZonePlanner.needsZone([zone(1)], 20 + lat(2.6), -103),
        isTrue, // a 2.4 km del borde
      );
    });

    test('basta con que UNA zona lo cubra con margen', () {
      final far = zone(1, lat: 40);
      final near = zone(2);

      expect(OfflineZonePlanner.needsZone([far, near], 20, -103), isFalse);
    });

    test('zonas vecinas: el borde de una no obliga si la otra cubre', () {
      final point = 20.0;
      final lng = -103 + 0.04; // ~4.2 km al este del centro de la zona 1
      final neighbor = zone(2, lng: lng + 0.019); // centro ~2 km más al este

      expect(OfflineZonePlanner.needsZone([zone(1)], point, lng), isTrue);
      expect(
        OfflineZonePlanner.needsZone([zone(1), neighbor], point, lng),
        isFalse,
      );
    });
  });

  group('isCovered', () {
    test('sin margen', () {
      expect(OfflineZonePlanner.isCovered([zone(1)], 20 + lat(4.5), -103), isTrue);
      expect(OfflineZonePlanner.isCovered([zone(1)], 20 + lat(5.5), -103), isFalse);
      expect(OfflineZonePlanner.isCovered(const [], 20, -103), isFalse);
    });
  });

  group('toPrune', () {
    test('no borra nada mientras quepa una más', () {
      final zones = [for (var i = 0; i < 5; i++) zone(i)];

      expect(OfflineZonePlanner.toPrune(zones), isEmpty);
    });

    test('al llegar al tope borra las más viejas para dejar sitio', () {
      final zones = [
        for (var i = 0; i < 6; i++) zone(i, at: DateTime(2026, 1, 1 + i)),
      ];

      final prune = OfflineZonePlanner.toPrune(zones);

      expect(prune.map((z) => z.id), [0]); // la más vieja
    });

    test('si hay de más borra varias, de la más vieja a la más nueva', () {
      final zones = [
        zone(10, at: DateTime(2026, 3, 1)),
        zone(11, at: DateTime(2026, 1, 1)),
        zone(12, at: DateTime(2026, 2, 1)),
        zone(13, at: DateTime(2026, 4, 1)),
      ];

      final prune = OfflineZonePlanner.toPrune(zones, maxZones: 2);

      expect(prune.map((z) => z.id), [11, 12, 10]); // se queda la 13
    });

    test('no modifica la lista recibida', () {
      final zones = [zone(1, at: DateTime(2026, 5, 1)), zone(2, at: DateTime(2026, 1, 1))];

      OfflineZonePlanner.toPrune(zones, maxZones: 1);

      expect(zones.map((z) => z.id), [1, 2]);
    });
  });

  group('isStale y hasFreshZone', () {
    final now = DateTime(2026, 11, 25, 12);

    test('vieja a partir de 30 días', () {
      expect(
        OfflineZonePlanner.isStale(zone(1, at: now.subtract(const Duration(days: 29))), now),
        isFalse,
      );
      expect(
        OfflineZonePlanner.isStale(zone(1, at: now.subtract(const Duration(days: 31))), now),
        isTrue,
      );
    });

    test('reciente si cubre con margen y se guardó hace menos de 12 h', () {
      final recent = zone(1, at: now.subtract(const Duration(hours: 2)));
      final old = zone(2, at: now.subtract(const Duration(hours: 13)));

      expect(OfflineZonePlanner.hasFreshZone([recent], 20, -103, now), isTrue);
      expect(OfflineZonePlanner.hasFreshZone([old], 20, -103, now), isFalse);
      // reciente pero otro lugar
      expect(OfflineZonePlanner.hasFreshZone([recent], 30, -103, now), isFalse);
    });
  });

  test('totalBytes suma el espacio de todas', () {
    expect(
      OfflineZonePlanner.totalBytes([zone(1, bytes: 10), zone(2, bytes: 32)]),
      42,
    );
    expect(OfflineZonePlanner.totalBytes(const []), 0);
  });
}
