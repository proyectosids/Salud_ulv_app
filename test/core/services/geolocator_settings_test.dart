import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sensors/geolocator_sensor.dart';

// UC-202 · la ubicación se configura según el sistema: en iOS debe poder seguir
// en segundo plano; en Android queda como antes.

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('iOS pide ubicación en segundo plano como actividad física', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

    final settings = GeolocatorSensor.settingsFor(
      accuracy: LocationAccuracy.high,
      distanceFilter: 1,
    );

    expect(settings, isA<AppleSettings>());
    final apple = settings as AppleSettings;
    expect(apple.allowBackgroundLocationUpdates, isTrue);
    expect(apple.activityType, ActivityType.fitness);
    expect(
      apple.pauseLocationUpdatesAutomatically,
      isFalse,
      reason: 'el sistema no debe pausar las lecturas en plena caminata',
    );
    expect(apple.showBackgroundLocationIndicator, isTrue);
    expect(apple.accuracy, LocationAccuracy.high);
    expect(apple.distanceFilter, 1);
  });

  test('Android conserva los ajustes de siempre', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;

    final settings = GeolocatorSensor.settingsFor(
      accuracy: LocationAccuracy.lowest,
      distanceFilter: 4,
    );

    expect(settings, isNot(isA<AppleSettings>()));
    expect(settings, isNot(isA<AndroidSettings>()));
    expect(settings.accuracy, LocationAccuracy.lowest);
    expect(settings.distanceFilter, 4);
  });
}
