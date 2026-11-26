import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/services/offline_map/offline_map_store.dart';
import 'package:salud_ulv_app/src/core/services/offline_map/offline_zone_planner.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/offline_map_bloc/offline_map_cubit.dart';

// Mapas sin conexión: cuándo se guarda sola una zona, el botón manual, el
// borrado de las viejas y los avisos.

class FakeStore implements OfflineMapStore {
  FakeStore({this.supported = true, List<SavedZone>? zones})
    : saved = [...?zones];

  bool supported;
  final List<SavedZone> saved;
  final downloads = <ZoneBounds>[];
  final deleted = <int>[];
  final invalidated = <int>[];
  bool fail = false;
  Completer<void>? gate;
  int _nextId = 100;
  int bytesPerZone = 4000000;

  @override
  Future<bool> get isSupported async => supported;

  @override
  Future<List<SavedZone>> zones() async => [...saved];

  @override
  Future<SavedZone> download(
    ZoneBounds bounds, {
    required double centerLat,
    required double centerLng,
    required DateTime now,
    void Function(double progress)? onProgress,
  }) async {
    downloads.add(bounds);
    onProgress?.call(0.5);
    await gate?.future;
    if (fail) throw const OfflineMapException('falló');
    final zone = SavedZone(
      id: _nextId++,
      centerLat: centerLat,
      centerLng: centerLng,
      radiusKm: OfflineZoneRules.radiusKm,
      savedAt: now,
      bytes: bytesPerZone,
    );
    saved.add(zone);
    return zone;
  }

  @override
  Future<void> delete(int id) async {
    deleted.add(id);
    saved.removeWhere((z) => z.id == id);
  }

  @override
  Future<void> invalidate(int id) async => invalidated.add(id);
}

class FakeConnectivity implements ConnectivityProbe {
  FakeConnectivity({this.online = true});
  bool online;
  final controller = StreamController<bool>.broadcast();

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<bool> get changes => controller.stream;
}

void main() {
  var now = DateTime(2026, 11, 25, 12);
  late FakeStore store;
  late FakeConnectivity net;
  late OfflineMapCubit cubit;

  Future<void> make({
    FakeStore? withStore,
    bool online = true,
  }) async {
    store = withStore ?? FakeStore();
    net = FakeConnectivity(online: online);
    cubit = OfflineMapCubit(store: store, connectivity: net, clock: () => now);
    addTearDown(cubit.close);
    await cubit.start();
  }

  setUp(() => now = DateTime(2026, 11, 25, 12));

  group('Arranque', () {
    test('sin soporte no hace nada y lo marca', () async {
      await make(withStore: FakeStore(supported: false));

      expect(cubit.state.supported, isFalse);

      await cubit.onPosition(20, -103);
      await cubit.saveZoneHere(20, -103);
      expect(store.downloads, isEmpty);
    });

    test('lee las zonas guardadas y si hay conexión', () async {
      await make(
        withStore: FakeStore(
          zones: [
            SavedZone(
              id: 1,
              centerLat: 20,
              centerLng: -103,
              radiusKm: 5,
              savedAt: now,
              bytes: 3000000,
            ),
          ],
        ),
      );

      expect(cubit.state.supported, isTrue);
      expect(cubit.state.online, isTrue);
      expect(cubit.state.zones, hasLength(1));
      expect(cubit.state.totalBytes, 3000000);
    });

    test('sigue los cambios de conexión', () async {
      await make();

      net.controller.add(false);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.online, isFalse);

      net.controller.add(true);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.online, isTrue);
    });

    test('empezar dos veces no rompe nada', () async {
      await make();
      await cubit.start();

      net.controller.add(false);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.online, isFalse);
    });

    test('revalida las zonas de más de 30 días', () async {
      final oldZone = SavedZone(
        id: 7,
        centerLat: 20,
        centerLng: -103,
        radiusKm: 5,
        savedAt: now.subtract(const Duration(days: 45)),
      );
      final fresh = SavedZone(
        id: 8,
        centerLat: 21,
        centerLng: -103,
        radiusKm: 5,
        savedAt: now.subtract(const Duration(days: 2)),
      );

      await make(withStore: FakeStore(zones: [oldZone, fresh]));

      expect(store.invalidated, [7]);
    });
  });

  group('Guardado automático', () {
    test('con conexión y sin zonas, baja una zona de 5 km alrededor', () async {
      await make();

      await cubit.onPosition(20, -103);

      expect(store.downloads, hasLength(1));
      expect(store.downloads.single, OfflineZonePlanner.boundsAround(20, -103));
      expect(cubit.state.zones, hasLength(1));
      expect(cubit.state.downloading, isFalse);
      expect(cubit.state.progress, isNull);
    });

    test('en automático NO avisa (no interrumpe a quien camina)', () async {
      await make();

      await cubit.onPosition(20, -103);

      expect(cubit.state.notice, OfflineMapNotice.none);
      expect(cubit.state.noticeId, 0);
    });

    test('muestra el avance mientras baja', () async {
      await make();
      store.gate = Completer<void>();

      final pending = cubit.onPosition(20, -103);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.downloading, isTrue);
      expect(cubit.state.progress, 0.5);

      store.gate!.complete();
      await pending;

      expect(cubit.state.downloading, isFalse);
    });

    test('sin conexión no descarga', () async {
      await make(online: false);

      await cubit.onPosition(20, -103);

      expect(store.downloads, isEmpty);
    });

    test('si ya hay una zona que cubre con margen, no baja otra', () async {
      await make();
      await cubit.onPosition(20, -103);
      store.downloads.clear();

      await cubit.onPosition(20.01, -103, force: true);

      expect(store.downloads, isEmpty);
    });

    test('al acercarse al borde (a <2.5 km) baja la siguiente centrada ahí',
        () async {
      await make();
      await cubit.onPosition(20, -103);

      final nearEdge = 20 + 3 / 111.32; // a 2 km del borde
      await cubit.onPosition(nearEdge, -103, force: true);

      expect(store.downloads, hasLength(2));
      expect(
        store.downloads.last,
        OfflineZonePlanner.boundsAround(nearEdge, -103),
      );
      expect(cubit.state.zones, hasLength(2));
    });

    test('no empieza otra descarga mientras hay una en curso', () async {
      await make();
      store.gate = Completer<void>();

      final first = cubit.onPosition(20, -103);
      await Future<void>.delayed(Duration.zero);
      await cubit.onPosition(30, -103, force: true);

      expect(store.downloads, hasLength(1));
      store.gate!.complete();
      await first;
    });

    test('revisa como máximo una vez por minuto, salvo force', () async {
      await make();
      await cubit.onPosition(20, -103); // revisa y baja
      await cubit.deleteAll();
      store.downloads.clear();

      now = now.add(const Duration(seconds: 30));
      await cubit.onPosition(20, -103);
      expect(store.downloads, isEmpty, reason: 'a los 30 s no revisa');

      now = now.add(const Duration(seconds: 31));
      await cubit.onPosition(20, -103);
      expect(store.downloads, hasLength(1), reason: 'pasado el minuto sí');
    });

    test('force salta la espera (al iniciar una actividad)', () async {
      await make();
      await cubit.onPosition(20, -103);
      await cubit.deleteAll();
      store.downloads.clear();

      await cubit.onPosition(20, -103, force: true);

      expect(store.downloads, hasLength(1));
    });

    test('tras un fallo no insiste en 5 minutos', () async {
      await make();
      store.fail = true;

      await cubit.onPosition(20, -103);
      expect(store.downloads, hasLength(1));
      expect(cubit.state.downloading, isFalse);
      expect(cubit.state.notice, OfflineMapNotice.none); // en silencio

      now = now.add(const Duration(minutes: 2));
      await cubit.onPosition(20, -103, force: true);
      expect(store.downloads, hasLength(1), reason: 'aún en espera');

      now = now.add(const Duration(minutes: 4));
      store.fail = false;
      await cubit.onPosition(20, -103, force: true);
      expect(store.downloads, hasLength(2));
      expect(cubit.state.zones, hasLength(1));
    });
  });

  group('Botón "Guardar esta zona"', () {
    test('baja la zona y avisa con su tamaño', () async {
      await make();

      await cubit.saveZoneHere(20, -103);

      expect(store.downloads, hasLength(1));
      expect(cubit.state.notice, OfflineMapNotice.saved);
      expect(cubit.state.noticeBytes, 4000000);
      expect(cubit.state.noticeId, 1);
    });

    test('sin ubicación avisa', () async {
      await make();

      await cubit.saveZoneHere(null, null);

      expect(cubit.state.notice, OfflineMapNotice.needsLocation);
      expect(store.downloads, isEmpty);
    });

    test('sin conexión avisa', () async {
      await make(online: false);

      await cubit.saveZoneHere(20, -103);

      expect(cubit.state.notice, OfflineMapNotice.needsConnection);
      expect(store.downloads, isEmpty);
    });

    test('si ya se guardó hace poco avisa y no repite', () async {
      await make();
      await cubit.saveZoneHere(20, -103);
      store.downloads.clear();
      now = now.add(const Duration(hours: 1));

      await cubit.saveZoneHere(20.01, -103);

      expect(cubit.state.notice, OfflineMapNotice.alreadySaved);
      expect(store.downloads, isEmpty);
    });

    test('pasadas 12 h sí la vuelve a bajar', () async {
      await make();
      await cubit.saveZoneHere(20, -103);
      now = now.add(const Duration(hours: 13));

      await cubit.saveZoneHere(20, -103);

      expect(store.downloads, hasLength(2));
    });

    test('si falla, avisa del fallo y queda lista para reintentar', () async {
      await make();
      store.fail = true;

      await cubit.saveZoneHere(20, -103);

      expect(cubit.state.notice, OfflineMapNotice.failed);
      expect(cubit.state.downloading, isFalse);

      store.fail = false;
      await cubit.saveZoneHere(20, -103);
      expect(cubit.state.notice, OfflineMapNotice.saved);
    });

    test('cada aviso tiene un número nuevo, aunque sea el mismo', () async {
      await make(online: false);

      await cubit.saveZoneHere(20, -103);
      final first = cubit.state.noticeId;
      await cubit.saveZoneHere(20, -103);

      expect(cubit.state.noticeId, first + 1);
    });

    test('un fallo manual no bloquea el automático', () async {
      await make();
      store.fail = true;
      await cubit.saveZoneHere(20, -103);
      store.fail = false;

      await cubit.onPosition(20, -103, force: true);

      expect(cubit.state.zones, hasLength(1));
    });
  });

  group('Zonas viejas', () {
    test('al llegar al tope se borra la más vieja', () async {
      final zones = [
        for (var i = 0; i < 6; i++)
          SavedZone(
            id: i,
            centerLat: 40.0 + i,
            centerLng: -103,
            radiusKm: 5,
            savedAt: DateTime(2026, 11, 1 + i),
          ),
      ];
      await make(withStore: FakeStore(zones: zones));

      await cubit.onPosition(20, -103);

      expect(store.deleted, [0]);
      expect(cubit.state.zones, hasLength(6));
      expect(cubit.state.zones.any((z) => z.id == 0), isFalse);
      expect(cubit.state.zones.any((z) => z.centerLat == 20), isTrue);
    });

    test('deleteAll borra todo y avisa', () async {
      await make();
      await cubit.onPosition(20, -103);

      await cubit.deleteAll();

      expect(cubit.state.zones, isEmpty);
      expect(cubit.state.notice, OfflineMapNotice.deleted);
    });
  });

  group('covers', () {
    test('dice si una zona guardada cubre el punto (para el modo sin red)',
        () async {
      await make();
      await cubit.onPosition(20, -103);

      expect(cubit.state.covers(20.01, -103), isTrue);
      expect(cubit.state.covers(25, -103), isFalse);
    });
  });
}
