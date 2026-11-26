import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart'
    show PolylineLayer, Polyline, RichAttributionWidget;
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/location_usecases.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/services/offline_map/offline_map_store.dart';
import 'package:salud_ulv_app/src/core/services/offline_map/offline_zone_planner.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/offline_map_bloc/offline_map_cubit.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/exercise tracking/exercise_tracking_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart' show SimpleButton;
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/exercise_traker_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart';

import '../helpers/fake_exercise_goals.dart';

// La pantalla de tracking completa: arma tarjeta, botones y panel sin errores
// de diseño y su listener sigue al bloc (ubicaciones, guardar, descartar).
// El mapa en sí necesita la ubicación del teléfono y no se prueba aquí (ver
// tracking_map_live_test.dart).

class _FakeUseCase implements IExerciseTrackUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePermissions implements IExercisePermissionService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestBloc extends ExerciseTrackingBloc {
  _TestBloc()
    : super(
        usecases: {for (final t in ExerciseType.values) t: _FakeUseCase()},
        permissionService: _FakePermissions(),
      );

  void push(ExerciseTrackingState state) => emit(state);
}

/// Ubicación actual fija (el teléfono real no está disponible en pruebas).
class _FakeLocation implements IGetUserCurrentLocation {
  /// Cuántas veces se pidió la ubicación.
  int calls = 0;

  @override
  Future<Coordinates?> execute() async {
    calls++;
    return _here;
  }
}

/// Sin soporte de mapas sin conexión: el botón de guardar no se muestra.
class _NoOfflineStore implements OfflineMapStore {
  @override
  Future<bool> get isSupported async => false;
  @override
  Future<List<SavedZone>> zones() async => const [];
  @override
  Future<SavedZone> download(ZoneBounds bounds,
          {required double centerLat,
          required double centerLng,
          required DateTime now,
          void Function(double progress)? onProgress}) =>
      throw UnimplementedError();
  @override
  Future<void> delete(int id) async {}
  @override
  Future<void> invalidate(int id) async {}
}

class _NoConnectivity implements ConnectivityProbe {
  @override
  Future<bool> isOnline() async => true;
  @override
  Stream<bool> get changes => const Stream.empty();
}

/// El teléfono no entrega ubicación (sin permiso o sin señal).
class _NoLocation implements IGetUserCurrentLocation {
  @override
  Future<Coordinates?> execute() async => null;
}

const _here = Coordinates(latitude: 20.0, longitude: -103.0);
const _next = Coordinates(latitude: 20.0001, longitude: -103.0001);

TrackingExercise _tracking(Coordinates current) => TrackingExercise(
  selectedType: ExerciseType.walk,
  timeElapsed: const Duration(seconds: 5),
  distance: 12,
  steps: 15,
  startLocation: _here,
  currentLocation: current,
);

void main() {
  late _TestBloc bloc;

  Future<void> pumpPage(
    WidgetTester tester, {
    IGetUserCurrentLocation? location,
  }) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    bloc = _TestBloc();
    final goals = goalsBlocWith();
    final offline = OfflineMapCubit(
      store: _NoOfflineStore(),
      connectivity: _NoConnectivity(),
    );
    addTearDown(bloc.close);
    addTearDown(goals.close);
    addTearDown(offline.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          extensions: const [
            AppColors.light,
            AppSpacing.standard,
            AppFonts.standard,
            AppIconSizes.standard,
            AppShadows.standard,
          ],
        ),
        home: MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseTrackingBloc>.value(value: bloc),
            BlocProvider<ExerciseGoalsBloc>.value(value: goals),
            BlocProvider<OfflineMapCubit>.value(value: offline),
          ],
          child: ExerciseTrackerMainPage(currentLocationUseCase: location),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }

  // Sin teléfono la ubicación queda "cargando" y su indicador anima para
  // siempre: pumpAndSettle nunca terminaría. Se avanza un tiempo acotado, de
  // sobra para las animaciones de la pantalla (200-250 ms).
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  // Quita la pantalla para que su seguimiento cancele los temporizadores.
  Future<void> closePage(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets('arma tarjeta superior, botones del mapa y panel inferior', (
    tester,
  ) async {
    await pumpPage(tester);

    expect(find.byType(TrackingMetricsCard), findsOneWidget);
    expect(find.byType(TrackingBottomControls), findsOneWidget);
    expect(find.byTooltip('Cambiar estilo del mapa'), findsOneWidget);
    expect(find.byTooltip('Centrar en mi ubicación'), findsOneWidget);
    expect(find.byTooltip('Iniciar'), findsOneWidget);
    expect(find.byTooltip('Elegir ejercicio'), findsOneWidget);
    expect(find.textContaining('Listo para comenzar'), findsNothing);
    expect(tester.takeException(), isNull);

    await closePage(tester);
  });

  testWidgets('los botones del mapa quedan a la derecha, bajo la tarjeta', (
    tester,
  ) async {
    await pumpPage(tester);

    final card = tester.getRect(find.byType(TrackingMetricsCard));
    final style = tester.getRect(find.byTooltip('Cambiar estilo del mapa'));
    final locate = tester.getRect(find.byTooltip('Centrar en mi ubicación'));

    expect(style.top, greaterThanOrEqualTo(card.bottom));
    expect(locate.top, greaterThanOrEqualTo(style.bottom));
    expect(style.right, closeTo(400 - 16, 1)); // margen de 16 px
    expect(locate.right, closeTo(400 - 16, 1));

    await closePage(tester);
  });

  testWidgets('el panel inferior queda pegado abajo y centrado', (
    tester,
  ) async {
    await pumpPage(tester);

    final controls = tester.getRect(find.byType(TrackingBottomControls));
    expect(controls.bottom, closeTo(800 - 8, 1));
    expect(controls.center.dx, closeTo(200, 1));

    await closePage(tester);
  });

  testWidgets('con actividad el botón "mi ubicación" se resalta y el menú '
      'de ejercicio se oculta', (tester) async {
    await pumpPage(tester);
    expect(find.byIcon(Icons.location_searching_rounded), findsOneWidget);
    expect(find.byTooltip('Elegir ejercicio'), findsOneWidget);

    bloc.push(_tracking(_here));
    await settle(tester);

    expect(find.byIcon(Icons.my_location_rounded), findsOneWidget);
    expect(find.byTooltip('Elegir ejercicio'), findsNothing);
    expect(find.byTooltip('Pausar'), findsOneWidget);

    await closePage(tester);
  });

  testWidgets('con actividad el panel respeta el área segura inferior', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.resetPadding);
    await pumpPage(tester);

    final idle = tester.getRect(find.byType(TrackingBottomControls)).bottom;

    bloc.push(_tracking(_here));
    await settle(tester);
    final active = tester.getRect(find.byType(TrackingBottomControls)).bottom;

    // Sin actividad la barra de navegación está debajo; con ella oculta, la
    // pantalla llega al borde y el panel sube lo que mide el área segura.
    expect(idle, closeTo(800 - 8, 1));
    expect(active, closeTo(800 - 8 - 34, 1));

    await closePage(tester);
  });

  testWidgets('recorre una actividad completa sin errores', (tester) async {
    await pumpPage(tester);

    bloc.push(_tracking(_here));
    await tester.pump(const Duration(seconds: 1));
    bloc.push(_tracking(_next)); // segunda ubicación: empieza a deslizar
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 250));
    bloc.push(
      const ExercisePaused(
        selectedType: ExerciseType.walk,
        timeElapsed: Duration(seconds: 7),
        currentLocation: _next,
      ),
    );
    await settle(tester);
    expect(find.byTooltip('Guardar actividad'), findsOneWidget);

    bloc.push(
      const ExerciseSaved(
        selectedType: ExerciseType.walk,
        endLocation: _next,
      ),
    );
    bloc.push(const ExerciseInitial(selectedType: ExerciseType.walk));
    await settle(tester);

    expect(find.byTooltip('Iniciar'), findsOneWidget);
    expect(find.byIcon(Icons.location_searching_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);

    await closePage(tester);
  });

  testWidgets('descartar la actividad también deja la pantalla lista', (
    tester,
  ) async {
    await pumpPage(tester);

    bloc.push(_tracking(_here));
    await tester.pump(const Duration(seconds: 1));
    bloc.push(const ExerciseDiscarded(selectedType: ExerciseType.walk));
    bloc.push(const ExerciseInitial(selectedType: ExerciseType.walk));
    await settle(tester);

    expect(find.byTooltip('Iniciar'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await closePage(tester);
  });

  // ───────── Con el mapa (ubicación fija inyectada) ─────────

  Iterable<Polyline> drawnPolylines(WidgetTester tester) => tester
      .widgetList(find.byWidgetPredicate((widget) => widget is PolylineLayer))
      .expand((layer) => (layer as PolylineLayer).polylines);

  bool endsAt(Polyline line, Coordinates point) =>
      line.points.last == LatLng(point.latitude, point.longitude);

  group('Con el mapa', () {
    testWidgets('el mapa aparece con la ubicación actual', (tester) async {
      await pumpPage(tester, location: _FakeLocation());
      await settle(tester);

      expect(find.byType(MapWidget), findsOneWidget);
      expect(tester.takeException(), isNull);

      await closePage(tester);
    });

    testWidgets('la atribución del mapa queda sobre los controles, no tapada '
        'por el panel', (tester) async {
      tester.view.padding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.resetPadding);
      await pumpPage(tester, location: _FakeLocation());
      await settle(tester);

      double gap() =>
          tester.getRect(find.byType(TrackingBottomControls)).top -
          tester.getRect(find.byType(RichAttributionWidget)).bottom;

      // Sin actividad (selector + panel) y con actividad (solo el panel, que
      // baja hasta el área segura): en ambos la atribución queda encima.
      expect(gap(), greaterThanOrEqualTo(0), reason: 'sin actividad');

      bloc.push(_tracking(_here));
      await settle(tester);
      await settle(tester);
      expect(gap(), greaterThanOrEqualTo(0), reason: 'con actividad');

      await closePage(tester);
    });

    testWidgets('durante la actividad no se pide la ubicación cada segundo '
        '(eso movía el mapa a saltos)', (tester) async {
      final location = _FakeLocation();
      await pumpPage(tester, location: location);
      await settle(tester);
      final atStart = location.calls;
      expect(atStart, greaterThanOrEqualTo(1));

      bloc.push(_tracking(_here));
      for (var second = 1; second <= 5; second++) {
        await tester.pump(const Duration(seconds: 1));
        bloc.push(
          TrackingExercise(
            selectedType: ExerciseType.walk,
            timeElapsed: Duration(seconds: 5 + second),
            startLocation: _here,
            currentLocation: _next,
          ),
        );
      }
      await tester.pump(const Duration(seconds: 1));

      expect(location.calls, atStart);

      // Sin actividad, la pantalla sí vuelve a centrarse en el usuario.
      bloc.push(const ExerciseDiscarded(selectedType: ExerciseType.walk));
      bloc.push(const ExerciseInitial(selectedType: ExerciseType.walk));
      await settle(tester);
      expect(location.calls, greaterThan(atStart));

      await closePage(tester);
    });

    testWidgets('la punta de la ruta avanza con el marcador en lugar de '
        'saltar a la ubicación nueva', (tester) async {
      await pumpPage(tester, location: _FakeLocation());
      await settle(tester);

      bloc.push(_tracking(_here));
      await tester.pump(const Duration(seconds: 1));
      expect(drawnPolylines(tester), isEmpty); // un solo punto: no hay línea

      // Llega la segunda ubicación: el marcador parte de la primera.
      bloc.push(_tracking(_next));
      await tester.pump();

      final lines = drawnPolylines(tester).toList();
      expect(lines, isNotEmpty, reason: 'el tramo en vivo se dibuja');
      expect(
        lines.any((line) => endsAt(line, _next)),
        isFalse,
        reason: 'la línea aún no llega a la ubicación nueva',
      );
      expect(
        lines.any(
          (line) => line.points.first == LatLng(_here.latitude, _here.longitude),
        ),
        isTrue,
      );

      await closePage(tester);
    });

    testWidgets('al guardar o descartar, la ruta y el seguimiento se limpian', (
      tester,
    ) async {
      await pumpPage(tester, location: _FakeLocation());
      await settle(tester);
      bloc.push(_tracking(_here));
      await tester.pump(const Duration(seconds: 1));
      bloc.push(_tracking(_next));
      await tester.pump();
      expect(drawnPolylines(tester), isNotEmpty);

      bloc.push(const ExerciseDiscarded(selectedType: ExerciseType.walk));
      bloc.push(const ExerciseInitial(selectedType: ExerciseType.walk));
      await settle(tester);

      expect(drawnPolylines(tester), isEmpty);
      expect(find.byIcon(Icons.location_searching_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);

      await closePage(tester);
    });
  });

  // ───────── Sin ubicación ─────────

  group('Sin ubicación', () {
    testWidgets('el mapa se muestra igual y ya no hay botón "Obtener '
        'ubicación"', (tester) async {
      await pumpPage(tester, location: _NoLocation());
      await settle(tester);

      expect(find.byType(MapWidget), findsOneWidget);
      expect(find.byType(SimpleButton), findsNothing);
      expect(find.text('Obtener ubicación'), findsNothing);
      // Y no se avisa por algo que la persona no pidió.
      expect(find.text('Ubicación actual no disponible'), findsNothing);
      expect(tester.takeException(), isNull);

      await closePage(tester);
    });

    testWidgets('"mi ubicación" reintenta y avisa si sigue sin haberla', (
      tester,
    ) async {
      await pumpPage(tester, location: _NoLocation());
      await settle(tester);

      await tester.tap(find.byTooltip('Centrar en mi ubicación'));
      await settle(tester);

      expect(find.text('Ubicación actual no disponible'), findsOneWidget);

      await closePage(tester);
    });
  });
}
