import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/tracking_map_follower.dart';

// Seguimiento suave del usuario en el mapa de tracking: la posición se desliza
// entre las ubicaciones de cada segundo (un paso cada 250 ms) y, si la persona
// mueve el mapa, a los 5 s vuelve a enfocarla.

void main() {
  final t0 = DateTime(2026, 11, 24, 12);
  const a = LatLng(20.000, -103.000);
  const b = LatLng(20.004, -103.008);
  const c = LatLng(20.008, -103.016);

  // Sin temporizador real: los pasos se disparan a mano con tick().
  TrackingMapFollower newFollower() =>
      TrackingMapFollower(tickInterval: const Duration(hours: 1));

  late TrackingMapFollower follower;

  setUp(() => follower = newFollower());
  tearDown(() => follower.dispose());

  double fraction(LatLng point) =>
      (point.latitude - a.latitude) / (b.latitude - a.latitude);

  group('Deslizamiento entre ubicaciones', () {
    test('sin actividad ignora las ubicaciones', () {
      follower.onFix(a, at: t0);

      expect(follower.isActive, isFalse);
      expect(follower.displayed, isNull);
      expect(follower.positions, isNull);
    });

    test('la primera ubicación se muestra tal cual y no dibuja tramo', () {
      follower.start();
      follower.onFix(a, at: t0);

      expect(follower.displayed, a);
      expect(follower.liveSegment.value, isEmpty);
    });

    test('con la segunda avanza un cuarto por cada paso de 250 ms', () {
      follower.start();
      follower.onFix(a, at: t0);
      final t1 = t0.add(const Duration(seconds: 1));
      follower.onFix(b, at: t1);

      // Parte de la ubicación anterior, no salta a la nueva.
      expect(follower.displayed, a);
      expect(follower.liveSegment.value, [a, a]);

      for (final quarter in [1, 2, 3, 4]) {
        follower.tick(t1.add(Duration(milliseconds: 250 * quarter)));
        expect(fraction(follower.displayed!), closeTo(quarter / 4, 1e-9));
      }
      expect(follower.displayed, b);
      expect(follower.liveSegment.value, [a, b]);
    });

    test('nunca pasa de la ubicación destino', () {
      follower.start();
      follower.onFix(a, at: t0);
      final t1 = t0.add(const Duration(seconds: 1));
      follower.onFix(b, at: t1);

      follower.tick(t1.add(const Duration(seconds: 5)));

      expect(follower.displayed, b);
    });

    test('el marcador recibe una posición por paso (y la primera repetida '
        'al suscribirse tarde)', () async {
      follower.start();
      follower.onFix(a, at: t0);
      final t1 = t0.add(const Duration(seconds: 1));
      follower.onFix(b, at: t1);
      follower.tick(t1.add(const Duration(milliseconds: 250)));

      final latitudes = <double>[];
      final subscription = follower.positions!.listen(
        (position) => latitudes.add(position!.latitude),
      );
      follower.tick(t1.add(const Duration(milliseconds: 500)));
      await Future<void>.delayed(Duration.zero);
      await subscription.cancel();

      // Al suscribirse recibe la última (25 %) y luego el paso del 50 %.
      expect(latitudes, hasLength(2));
      expect(
        (latitudes.first - a.latitude) / (b.latitude - a.latitude),
        closeTo(0.25, 1e-9),
      );
      expect(
        (latitudes.last - a.latitude) / (b.latitude - a.latitude),
        closeTo(0.5, 1e-9),
      );
    });

    test('el marcador no dibuja círculo de precisión', () async {
      follower.start();
      follower.onFix(a, at: t0);

      final first = await follower.positions!.first;

      expect(first!.accuracy, 0);
    });

    test('la duración sigue el ritmo real de las ubicaciones', () {
      follower.start();
      follower.onFix(a, at: t0);
      // Esta tardó 2 s: el deslizamiento dura 2 s y a 1 s va a la mitad.
      final t2 = t0.add(const Duration(seconds: 2));
      follower.onFix(b, at: t2);

      follower.tick(t2.add(const Duration(seconds: 1)));

      expect(fraction(follower.displayed!), closeTo(0.5, 1e-9));
    });

    test('un hueco muy largo no deja el marcador moviéndose minutos', () {
      follower.start();
      follower.onFix(a, at: t0);
      final t = t0.add(const Duration(minutes: 3));
      follower.onFix(b, at: t);

      follower.tick(t.add(const Duration(seconds: 2)));

      // Tope de 2 s: ya llegó.
      expect(follower.displayed, b);
    });

    test('ubicaciones muy seguidas no deslizan más rápido que el mínimo', () {
      follower.start();
      follower.onFix(a, at: t0);
      final t = t0.add(const Duration(milliseconds: 50));
      follower.onFix(b, at: t);

      follower.tick(t.add(const Duration(milliseconds: 250)));

      // Mínimo 500 ms: a los 250 ms va a la mitad.
      expect(fraction(follower.displayed!), closeTo(0.5, 1e-9));
    });

    test('una ubicación que llega a mitad de camino parte de la anterior', () {
      follower.start();
      follower.onFix(a, at: t0);
      final t1 = t0.add(const Duration(seconds: 1));
      follower.onFix(b, at: t1);
      follower.tick(t1.add(const Duration(milliseconds: 500)));

      final t2 = t1.add(const Duration(seconds: 1));
      follower.onFix(c, at: t2);

      // El tramo vivo siempre une las dos últimas ubicaciones, sin retroceder
      // hacia un punto intermedio.
      expect(follower.liveSegment.value, [b, b]);
      expect(follower.displayed, b);
    });

    test('una ubicación repetida no reinicia el deslizamiento', () {
      follower.start();
      follower.onFix(a, at: t0);
      final t1 = t0.add(const Duration(seconds: 1));
      follower.onFix(b, at: t1);
      follower.tick(t1.add(const Duration(milliseconds: 500)));
      final halfway = follower.displayed;

      follower.onFix(b, at: t1.add(const Duration(milliseconds: 600)));

      expect(follower.displayed, halfway);
    });
  });

  group('Inicio y fin de la actividad', () {
    test('start siembra el marcador con la ubicación conocida', () async {
      follower.start(from: a);

      final first = await follower.positions!.first;

      expect(first!.latitude, a.latitude);
      expect(first.longitude, a.longitude);
      expect(follower.isActive, isTrue);
      expect(follower.following.value, isTrue);
    });

    test('stop deja el mapa libre y borra el tramo en vivo', () {
      follower.start(from: a);
      follower.onFix(a, at: t0);
      follower.onFix(b, at: t0.add(const Duration(seconds: 1)));

      follower.stop();

      expect(follower.isActive, isFalse);
      expect(follower.following.value, isFalse);
      expect(follower.positions, isNull);
      expect(follower.displayed, isNull);
      expect(follower.liveSegment.value, isEmpty);
    });

    test('una actividad nueva no hereda la posición de la anterior', () async {
      follower.start();
      follower.onFix(a, at: t0);
      follower.stop();

      follower.start(from: c);
      final first = await follower.positions!.first;

      expect(first!.latitude, c.latitude);
    });
  });

  group('Seguimiento y reenfoque', () {
    test('sin actividad tocar el mapa no hace nada', () {
      follower.userInteracted();

      expect(follower.following.value, isFalse);
    });

    testWidgets('al tocar el mapa se suspende y a los 5 s vuelve a enfocar', (
      tester,
    ) async {
      final aligns = <double?>[];
      follower.start();
      follower.alignRequests.listen(aligns.add);

      follower.userInteracted();
      expect(follower.following.value, isFalse);

      await tester.pump(const Duration(seconds: 4));
      expect(follower.following.value, isFalse);
      expect(aligns, isEmpty);

      await tester.pump(const Duration(seconds: 1, milliseconds: 1));
      expect(follower.following.value, isTrue);
      // null = conserva el zoom que dejó la persona.
      expect(aligns, [null]);
    });

    testWidgets('seguir tocando el mapa reinicia la espera de 5 s', (
      tester,
    ) async {
      follower.start();

      follower.userInteracted();
      await tester.pump(const Duration(seconds: 4));
      follower.userInteracted(); // arrastra de nuevo
      await tester.pump(const Duration(seconds: 4));
      expect(follower.following.value, isFalse);

      await tester.pump(const Duration(seconds: 1, milliseconds: 1));
      expect(follower.following.value, isTrue);
    });

    testWidgets('"mi ubicación" vuelve a seguir al instante y cancela la '
        'espera', (tester) async {
      final aligns = <double?>[];
      follower.start();
      follower.alignRequests.listen(aligns.add);
      follower.userInteracted();

      follower.recenter();
      await tester.pump(); // los eventos de un Stream llegan de forma asíncrona

      expect(follower.following.value, isTrue);
      expect(aligns, [null]);

      // La espera pendiente ya no dispara un segundo reenfoque.
      await tester.pump(const Duration(seconds: 6));
      expect(aligns, [null]);
    });

    testWidgets('recenter con zoom lo pide por el canal de alineación', (
      tester,
    ) async {
      final aligns = <double?>[];
      follower.start();
      follower.alignRequests.listen(aligns.add);

      follower.recenter(zoom: 18);
      await tester.pump();

      expect(follower.following.value, isTrue);
      expect(aligns, [18.0]);
    });

    testWidgets('detener la actividad cancela el reenfoque pendiente', (
      tester,
    ) async {
      final aligns = <double?>[];
      follower.start();
      follower.alignRequests.listen(aligns.add);
      follower.userInteracted();

      follower.stop();
      await tester.pump(const Duration(seconds: 6));

      expect(follower.following.value, isFalse);
      expect(aligns, isEmpty);
    });
  });

  group('Temporizador real', () {
    testWidgets('avanza solo cada 250 ms hasta llegar al destino', (
      tester,
    ) async {
      var now = t0;
      final timed = TrackingMapFollower(clock: () => now);
      addTearDown(timed.dispose);
      timed.start();
      timed.onFix(a);
      now = now.add(const Duration(seconds: 1));
      timed.onFix(b);

      final fractions = <double>[];
      for (var i = 0; i < 4; i++) {
        now = now.add(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 250));
        fractions.add(fraction(timed.displayed!));
      }

      expect(fractions[0], closeTo(0.25, 1e-9));
      expect(fractions[1], closeTo(0.5, 1e-9));
      expect(fractions[2], closeTo(0.75, 1e-9));
      expect(fractions[3], closeTo(1, 1e-9));

      // Ya llegó: el temporizador se detiene (no queda nada pendiente).
      await tester.pump(const Duration(seconds: 1));
      expect(timed.displayed, b);
    });
  });
}
