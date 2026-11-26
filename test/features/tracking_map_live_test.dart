import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_location_marker/flutter_map_location_marker.dart'
    show AlignOnUpdate;
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/tracking_map_follower.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart';

// Integración real con flutter_map: el mapa sigue al marcador, deja de seguirlo
// cuando la persona lo toca, conserva el zoom que ella dejó y a los 5 s vuelve
// a enfocarla. Es lo que arma ExerciseTrackerMainPage con TrackingMapFollower.

void main() {
  const start = LatLng(20.000, -103.000);
  // ~440 m al noreste por salto: a zoom 13 son varios píxeles por salto.
  LatLng stepFrom(LatLng p) => LatLng(p.latitude + 0.004, p.longitude + 0.004);

  late TrackingMapFollower follower;
  late MapController controller;
  late DateTime now;
  late LatLng lastFix;

  // Replica el cableado de la pantalla de tracking.
  Future<void> pumpLiveMap(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    now = DateTime(2026, 11, 24, 12);
    follower = TrackingMapFollower(clock: () => now);
    controller = MapController();
    addTearDown(follower.dispose);
    follower.start(from: start);
    lastFix = start;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: follower.following,
            builder: (context, following, _) => MapWidget(
              mapController: controller,
              initialCenter: start,
              positionStream: follower.positions,
              alignPositionStream: follower.alignRequests,
              alignPositionOnUpdate: following
                  ? AlignOnUpdate.always
                  : AlignOnUpdate.never,
              liveSegment: follower.liveSegment,
              onPositionChanged: (camera, hasGesture) {
                if (hasGesture) follower.userInteracted();
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Llega una ubicación nueva (una por segundo) y se deja correr 1 s en
  /// pasos de 250 ms, como la pantalla.
  Future<void> advanceOneSecond(WidgetTester tester) async {
    lastFix = stepFrom(lastFix);
    follower.onFix(lastFix);
    for (var i = 0; i < 4; i++) {
      now = now.add(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pump(const Duration(milliseconds: 300)); // fin de animaciones
  }

  double distanceToMarker() {
    final shown = follower.displayed!;
    return (controller.camera.center.latitude - shown.latitude).abs() +
        (controller.camera.center.longitude - shown.longitude).abs();
  }

  testWidgets('la cámara acompaña al marcador cada segundo', (tester) async {
    await pumpLiveMap(tester);
    // Primera ubicación del registro: sigue sin saltos hacia ella.
    follower.onFix(start);

    for (var i = 0; i < 3; i++) {
      await advanceOneSecond(tester);
      expect(distanceToMarker(), lessThan(1e-3), reason: 'segundo ${i + 1}');
    }

    expect(controller.camera.center.latitude, greaterThan(start.latitude));
    expect(tester.takeException(), isNull);
  });

  testWidgets('seguir no cambia el zoom que tenga el mapa', (tester) async {
    await pumpLiveMap(tester);
    follower.onFix(start);
    final zoom = controller.camera.zoom;

    await advanceOneSecond(tester);
    await advanceOneSecond(tester);

    expect(controller.camera.zoom, closeTo(zoom, 1e-6));
  });

  testWidgets('al arrastrar el mapa deja de seguir y a los 5 s vuelve', (
    tester,
  ) async {
    await pumpLiveMap(tester);
    follower.onFix(start);
    await advanceOneSecond(tester);
    expect(follower.following.value, isTrue);

    // La persona mueve el mapa con el dedo.
    await tester.drag(find.byType(FlutterMap), const Offset(-120, 80));
    await tester.pump();
    expect(follower.following.value, isFalse);
    final draggedTo = controller.camera.center;

    // Llegan más ubicaciones: la cámara NO la arrastra de vuelta.
    await advanceOneSecond(tester);
    await advanceOneSecond(tester);
    expect(follower.following.value, isFalse);
    expect(controller.camera.center, draggedTo);

    // Pasados 5 s sin tocar el mapa, vuelve a enfocar al usuario.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 400));
    expect(follower.following.value, isTrue);
    expect(distanceToMarker(), lessThan(1e-3));
  });

  testWidgets('al reenfocar conserva el zoom que dejó la persona', (
    tester,
  ) async {
    await pumpLiveMap(tester);
    follower.onFix(start);
    await advanceOneSecond(tester);

    // Rueda del ratón: es un gesto de la persona (acerca el mapa).
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(find.byType(FlutterMap)));
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(find.byType(FlutterMap)),
        scrollDelta: const Offset(0, -240),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final zoomChosen = controller.camera.zoom;
    expect(zoomChosen, isNot(closeTo(13, 0.01)), reason: 'el gesto acercó');
    expect(follower.following.value, isFalse);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 400));

    expect(follower.following.value, isTrue);
    expect(controller.camera.zoom, closeTo(zoomChosen, 1e-6));
    expect(distanceToMarker(), lessThan(1e-3));
  });

  testWidgets('"mi ubicación" vuelve al instante, sin esperar los 5 s', (
    tester,
  ) async {
    await pumpLiveMap(tester);
    follower.onFix(start);
    await advanceOneSecond(tester);

    await tester.drag(find.byType(FlutterMap), const Offset(-150, 100));
    await tester.pump();
    expect(follower.following.value, isFalse);

    follower.recenter();
    // La animación de la cámara arranca en el primer cuadro y avanza en los
    // siguientes.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(follower.following.value, isTrue);
    expect(distanceToMarker(), lessThan(1e-3));
  });
}
