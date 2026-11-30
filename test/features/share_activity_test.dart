import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/activity_summary.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/core/models/exercise_samples.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/repositories/services/activity_image_service.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/services/activity_save_rules.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/share_activity_bloc/share_activity_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/share_activity_bloc/share_activity_event.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/exercise tracking/activity_review_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/exercise tracking/share_activity_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/activity_summary_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/share_backgrounds.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/share_messages.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/share_activity_card.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/share_route_map.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/share_background_picker.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../helpers/fake_exercise_goals.dart';

// Resumen antes de guardar y compartir actividad, con casos de uso y servicio
// falsos (sin base de datos, sensores ni plugins). Las muestras de prueba no
// traen GPS, así que no se carga el mapa.

class _FakeUseCase implements IExerciseTrackUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePermissions implements IExercisePermissionService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingBloc extends ExerciseTrackingBloc {
  _RecordingBloc()
    : super(
        usecases: {for (final t in ExerciseType.values) t: _FakeUseCase()},
        permissionService: _FakePermissions(),
      );

  final events = <ExerciseTrackingEvent>[];

  void push(ExerciseTrackingState state) => emit(state);

  @override
  void add(ExerciseTrackingEvent event) => events.add(event);
}

class _FakeImageService implements IActivityImageService {
  Uint8List? photo;
  Uint8List? shared;
  Uint8List? saved;
  bool denyPermission = false;
  bool failShare = false;

  @override
  Future<Uint8List?> pickFromGallery() async => photo;

  @override
  Future<void> share(Uint8List png, {ui.Rect? origin}) async {
    if (failShare) throw Exception('share failed');
    shared = png;
  }

  @override
  Future<void> saveToGallery(Uint8List png) async {
    if (denyPermission) throw const ActivityImagePermissionException();
    saved = png;
  }
}

class _FakeCurrentSamples implements IGetRecentSamplesUseCase {
  @override
  Future<List<IActivitySample>?> execute() async => [
    ActivitySample(
      activityID: 'A',
      timestampMs: const Duration(seconds: 2),
      elevation: 5,
    ),
    ActivitySample(
      activityID: 'A',
      timestampMs: const Duration(seconds: 4),
      elevation: -3,
    ),
    ActivitySample(
      activityID: 'A',
      timestampMs: const Duration(seconds: 6),
      elevation: 4,
    ),
  ];
}

class _FakeSavedActivity implements IGetRecentExerciseUseCase {
  @override
  Future<IPhysicalActivity?> execute() async => Walk(
    activityID: 'A',
    userUUID: 'user',
    duration: const Duration(minutes: 41, seconds: 18),
    caloriesBurned: 168,
    registeredAt: DateTime(2026, 11, 27, 7, 42),
    distance: 3420,
    avgPace: 12.07,
    elevationGain: 9,
    avgCadence: 109,
    steps: 4512,
    avgSteps: 109,
  );
}

class _FakeSavedSamples implements IGetSamplesUseCase {
  @override
  Future<List<IActivitySample>?> execute(String activityID) async => const [];
}

ThemeData _theme() => ThemeData(
  extensions: const [
    AppColors.light,
    AppSpacing.standard,
    AppFonts.standard,
    AppIconSizes.standard,
    AppShadows.standard,
  ],
);

const _walkPaused = ExercisePaused(
  selectedType: ExerciseType.walk,
  timeElapsed: Duration(minutes: 41, seconds: 18),
  distance: 3420,
  steps: 4512,
  caloriesBurned: 168,
  cadence: 109,
);

final _summary = ActivitySummary(
  categoryID: ExerciseCategoryIds.walk,
  startedAt: DateTime(2026, 11, 27),
  duration: const Duration(minutes: 41, seconds: 18),
  distanceMeters: 3420,
  calories: 168,
  steps: 4512,
);

/// Avanza lo que depende de trabajo real (decodificar imágenes, exportar).
Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(done(), isTrue, reason: 'la pantalla no terminó a tiempo');
}

bool _imageReady(WidgetTester tester) => tester
    .widgetList<IgnorePointer>(
      find.ancestor(
        of: find.byTooltip('Descargar'),
        matching: find.byType(IgnorePointer),
      ),
    )
    .every((widget) => !widget.ignoring);

void main() {
  group('Actividad muy corta', () {
    test('caminata: 10 segundos y algún paso', () {
      bool savable(int seconds, int? steps) => isActivitySavable(
        categoryID: ExerciseCategoryIds.walk,
        elapsed: Duration(seconds: seconds),
        steps: steps,
      );
      expect(savable(10, 1), isTrue);
      expect(savable(9, 100), isFalse);
      expect(savable(60, 0), isFalse);
      expect(savable(60, null), isFalse);
    });

    test('running y ciclismo: 10 segundos y algo de distancia', () {
      for (final category in [
        ExerciseCategoryIds.running,
        ExerciseCategoryIds.cycling,
      ]) {
        bool savable(int seconds, double? distance) => isActivitySavable(
          categoryID: category,
          elapsed: Duration(seconds: seconds),
          distance: distance,
        );
        expect(savable(10, 1), isTrue);
        expect(savable(9, 500), isFalse);
        expect(savable(60, 0), isFalse);
        expect(savable(60, null), isFalse);
      }
    });
  });

  group('Datos de la imagen', () {
    List<String> labels(int category) => [
      for (final stat in shareStats(
        ActivitySummary(
          categoryID: category,
          startedAt: null,
          duration: const Duration(minutes: 5),
          distanceMeters: 1000,
        ),
      ))
        stat.label,
    ];

    test('cada ejercicio muestra su tercer dato', () {
      expect(labels(ExerciseCategoryIds.walk), [
        'Distancia',
        'Tiempo',
        'Pasos',
      ]);
      expect(labels(ExerciseCategoryIds.running).last, 'Ritmo');
      expect(labels(ExerciseCategoryIds.cycling).last, 'Velocidad');
    });

    test('las fotos predeterminadas existen', () {
      for (final path in shareBackgrounds) {
        expect(File(path).existsSync(), isTrue, reason: path);
      }
      expect(
        Directory(
          'assets/images/shareAct',
        ).listSync().where((file) => file.path.endsWith('.webp')).length,
        shareBackgrounds.length,
      );
    });
  });

  group('ShareActivityBloc', () {
    late _FakeImageService service;
    late ShareActivityBloc bloc;

    setUp(() {
      service = _FakeImageService();
      bloc = ShareActivityBloc(imageService: service, random: Random(3));
    });
    tearDown(() => bloc.close());

    Future<void> send(ShareActivityEvent event) async {
      bloc.add(event);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
    }

    test('abre con una foto y una frase de las listas', () {
      expect(shareBackgrounds, contains(bloc.state.background));
      expect(shareMessages, contains(bloc.state.message));
      expect(bloc.state.photo, isNull);
    });

    test('la foto de la galería reemplaza el fondo', () async {
      service.photo = Uint8List.fromList([1, 2, 3]);
      await send(const PickShareBackgroundEvent());
      expect(bloc.state.photo, service.photo);

      service.photo = null; // canceló: se queda la anterior
      await send(const PickShareBackgroundEvent());
      expect(bloc.state.photo, [1, 2, 3]);
    });

    test('se elige un fondo y se puede volver a la foto propia', () async {
      service.photo = Uint8List.fromList([1, 2, 3]);
      await send(const PickShareBackgroundEvent());
      expect(bloc.state.selectedPhoto, service.photo);

      await send(SelectShareBackgroundEvent(shareBackgrounds[4]));
      expect(bloc.state.background, shareBackgrounds[4]);
      expect(bloc.state.selectedPhoto, isNull);
      expect(bloc.state.photo, service.photo); // no se pierde

      await send(const SelectSharePhotoEvent());
      expect(bloc.state.selectedPhoto, service.photo);
    });

    test('abre con foto; el mapa la sustituye hasta elegir otra', () async {
      expect(bloc.state.useMap, isFalse);
      await send(const SelectShareMapEvent());
      expect(bloc.state.useMap, isTrue);

      await send(const ChangeShareMapStyleEvent(MapStyle.dark));
      expect(bloc.state.mapStyle, MapStyle.dark);

      await send(SelectShareBackgroundEvent(shareBackgrounds[2]));
      expect(bloc.state.useMap, isFalse);
      expect(bloc.state.mapStyle, MapStyle.dark); // se recuerda
    });

    test('un mapa predeterminado en 3D se usa en su versión plana', () async {
      for (final (preferred, flat) in [
        (MapStyle.maplibreSatellite3D, MapStyle.satellite),
        (MapStyle.vmap3D, MapStyle.normal),
        (MapStyle.hybrid, MapStyle.hybrid),
      ]) {
        final other = ShareActivityBloc(
          imageService: service,
          mapStyle: preferred,
        );
        expect(other.state.mapStyle, flat);
        await other.close();
      }
    });

    test('descargar avisa; sin permiso lo explica', () async {
      await send(DownloadActivityImageEvent(Uint8List(1)));
      expect(bloc.state.notice!.isError, isFalse);

      service.denyPermission = true;
      await send(DownloadActivityImageEvent(Uint8List(1)));
      expect(bloc.state.notice!.isError, isTrue);
      expect(bloc.state.notice!.message, contains('Permite el acceso'));
      expect(bloc.state.busy, isFalse);
    });

    test('un fallo al compartir termina en aviso', () async {
      service.failShare = true;
      await send(ShareActivityImageEvent(Uint8List(1)));
      expect(bloc.state.notice!.message, 'No se pudo compartir la imagen');
      expect(bloc.state.busy, isFalse);
    });
  });

  group('Pantallas', () {
    late _RecordingBloc tracking;
    late _FakeImageService service;

    Future<void> pump(WidgetTester tester, Widget home) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final goals = goalsBlocWith();
      addTearDown(goals.close);
      addTearDown(tracking.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseTrackingBloc>.value(value: tracking),
            BlocProvider<ExerciseGoalsBloc>.value(value: goals),
          ],
          child: MaterialApp(theme: _theme(), home: home),
        ),
      );
    }

    // Pantalla de partida con un botón que hace lo mismo que ✓.
    Widget finishHost() => Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => finishActivity(
            context,
            reviewBuilder: (summary) => ActivityReviewPage(
              summary: summary,
              currentSamples: _FakeCurrentSamples(),
              savedActivity: _FakeSavedActivity(),
              savedSamples: _FakeSavedSamples(),
              imageService: service,
            ),
          ),
          child: const Text('terminar'),
        ),
      ),
    );

    Future<void> openReview(
      WidgetTester tester, [
      ExerciseTrackingState state = _walkPaused,
    ]) async {
      await pump(tester, finishHost());
      tracking.push(state);
      await tester.tap(find.text('terminar'));
      await tester.pumpAndSettle();
    }

    setUp(() => service = _FakeImageService());

    testWidgets('muy corta: se manda a guardar y no se abre el resumen', (
      tester,
    ) async {
      tracking = _RecordingBloc();
      await openReview(
        tester,
        const ExercisePaused(
          selectedType: ExerciseType.walk,
          timeElapsed: Duration(seconds: 6),
          steps: 8,
        ),
      );

      expect(tracking.events.single, isA<SaveExerciseEvent>());
      expect(find.text('Resumen de actividad'), findsNothing);
    });

    testWidgets('el resumen muestra los datos y el desnivel de las muestras', (
      tester,
    ) async {
      tracking = _RecordingBloc();
      await openReview(tester);

      expect(tracking.events, isEmpty);
      expect(find.text('Resumen de actividad'), findsOneWidget);
      expect(find.text('3.42 km'), findsWidgets);
      expect(find.text('4512'), findsOneWidget);
      expect(find.text('12:05 /km'), findsOneWidget);
      expect(find.text('9 m'), findsOneWidget); // 5 + 4, sin la bajada
      expect(find.text('Guardar actividad'), findsOneWidget);
      expect(find.text('Descartar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('en pausa automática pasa a pausa de la persona', (
      tester,
    ) async {
      tracking = _RecordingBloc();
      await openReview(
        tester,
        const ExercisePaused(
          selectedType: ExerciseType.walk,
          timeElapsed: Duration(minutes: 8),
          steps: 700,
          pausedForInactivity: true,
        ),
      );

      expect(tracking.events.single, isA<PauseExerciseEvent>());
      expect(find.text('Resumen de actividad'), findsOneWidget);
    });

    testWidgets('atrás regresa sin guardar ni descartar', (tester) async {
      tracking = _RecordingBloc();
      await openReview(tester);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('terminar'), findsOneWidget);
      expect(tracking.events, isEmpty);
    });

    testWidgets('descartar pide confirmación y cierra el resumen', (
      tester,
    ) async {
      tracking = _RecordingBloc();
      await openReview(tester);

      await tester.tap(find.text('Descartar'));
      await tester.pumpAndSettle();
      expect(find.text('¿Descartar actividad?'), findsOneWidget);
      expect(tracking.events, isEmpty);

      await tester.tap(find.widgetWithText(TextButton, 'Descartar').last);
      await tester.pumpAndSettle();
      expect(tracking.events.single, isA<DiscardExerciseEvent>());

      tracking.push(const ExerciseDiscarded(selectedType: ExerciseType.walk));
      tracking.push(const ExerciseInitial());
      await tester.pumpAndSettle();
      expect(find.text('terminar'), findsOneWidget);
    });

    for (final (name, state) in <(String, ExerciseTrackingState)>[
      (
        'si el guardado falla',
        const ExerciseError(selectedType: ExerciseType.walk, message: 'x'),
      ),
      (
        'si se detiene sola',
        const ExerciseAutoStopped(
          selectedType: ExerciseType.walk,
          saved: true,
          message: 'x',
        ),
      ),
    ]) {
      testWidgets('$name se cierra sin abrir la imagen', (tester) async {
        tracking = _RecordingBloc();
        await openReview(tester);

        tracking.push(state);
        tracking.push(const ExerciseInitial());
        await tester.pumpAndSettle();

        expect(find.text('terminar'), findsOneWidget);
        expect(find.text('Actividad guardada'), findsNothing);
      });
    }

    testWidgets('al guardar abre la imagen y Continuar vuelve al inicio', (
      tester,
    ) async {
      tracking = _RecordingBloc();
      await openReview(tester);

      await tester.tap(find.text('Guardar actividad'));
      await tester.pump();
      expect(tracking.events.single, isA<SaveExerciseEvent>());
      expect(find.text('Guardar actividad'), findsNothing); // sin doble toque

      tracking.push(const ExerciseSaved(selectedType: ExerciseType.walk));
      tracking.push(const ExerciseInitial());
      await _until(
        tester,
        () =>
            find.text('Actividad guardada').evaluate().isNotEmpty &&
            find.text('Resumen de actividad').evaluate().isEmpty,
      );

      expect(find.text('Resumen de actividad'), findsNothing);
      expect(find.text('Compartir'), findsOneWidget);
      expect(find.bySemanticsLabel('Elegir de galería'), findsOneWidget);
      expect(find.byTooltip('Descargar'), findsOneWidget);

      await tester.tap(find.text('Continuar'));
      await _until(
        tester,
        () => find.text('Actividad guardada').evaluate().isEmpty,
      );
      expect(find.text('terminar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    ShareActivityCard card(WidgetTester tester) =>
        tester.widget<ShareActivityCard>(find.byType(ShareActivityCard));

    // Mapa falso: guarda lo que pidió la pantalla, sin pedir teselas.
    final maps =
        <
          ({
            Key key,
            MapStyle style,
            VoidCallback onLoaded,
            VoidCallback onError,
          })
        >[];

    Widget fakeMap({
      required Key key,
      required List<LatLng> route,
      required MapStyle style,
      required VoidCallback onLoaded,
      required VoidCallback onError,
    }) {
      maps.add((key: key, style: style, onLoaded: onLoaded, onError: onError));
      return ColoredBox(key: key, color: Colors.green);
    }

    Future<void> openWithRoute(WidgetTester tester) async {
      maps.clear();
      tracking = _RecordingBloc();
      await pump(
        tester,
        ShareActivityPage(
          summary: _summary.copyWith(
            route: const [LatLng(19.2, -96.95), LatLng(19.201, -96.949)],
          ),
          showContinue: true,
          imageService: service,
          random: Random(1),
          mapBuilder: fakeMap,
        ),
      );
      // La pantalla más baja que se contempla: no debe desbordarse.
      tester.view.physicalSize = const Size(360, 640);
      await _until(tester, () => _imageReady(tester));
    }

    Future<void> frames(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('el mapa sustituye a la foto, se espera a que cargue y se '
        'cambia su tipo', (tester) async {
      await openWithRoute(tester);
      expect(card(tester).map, isNull); // se abre sin mostrar la ubicación
      expect(find.byType(MapStyleButton), findsNothing);

      await tester.tap(find.bySemanticsLabel('Mapa'));
      await frames(tester);
      expect(card(tester).map, isNotNull);
      expect(card(tester).mapCredit, mapStyleAttribution(MapStyle.normal));
      expect(_imageReady(tester), isFalse); // aún sin teselas

      maps.last.onLoaded();
      await frames(tester);
      expect(_imageReady(tester), isTrue);
      final first = maps.last;

      await tester.tap(find.byType(MapStyleButton));
      await frames(tester);
      expect(find.text('Satélite'), findsOneWidget);
      expect(find.textContaining('3D'), findsNothing);

      await tester.tap(find.text('Satélite'));
      await frames(tester);
      expect(maps.last.style, MapStyle.satellite);
      first.onLoaded(); // el mapa anterior ya no cuenta
      await frames(tester);
      expect(_imageReady(tester), isFalse);
      maps.last.onLoaded();
      await frames(tester);
      expect(_imageReady(tester), isTrue);

      final photo = find.bySemanticsLabel(
        'Fondo 1 de ${shareBackgrounds.length}',
      );
      await tester.ensureVisible(photo);
      await frames(tester);
      await tester.tap(photo);
      await frames(tester);
      expect(card(tester).map, isNull);
      expect(find.byType(MapStyleButton), findsNothing);
      expect(card(tester).background, AssetImage(shareBackgrounds.first));
      expect(tester.takeException(), isNull);
    });

    testWidgets('si el mapa falla no se puede compartir y se reintenta', (
      tester,
    ) async {
      await openWithRoute(tester);
      await tester.tap(find.bySemanticsLabel('Mapa'));
      await frames(tester);

      maps.last.onError();
      await frames(tester);
      expect(find.textContaining('No se pudo cargar el mapa'), findsOneWidget);
      expect(_imageReady(tester), isFalse);
      final failed = maps.last.key;

      await tester.tap(find.text('Reintentar'));
      await frames(tester);
      expect(maps.last.key, isNot(failed));
      expect(find.textContaining('No se pudo cargar el mapa'), findsNothing);
      maps.last.onLoaded();
      await frames(tester);
      expect(_imageReady(tester), isTrue);
    });

    testWidgets('sin ruta no se ofrece el mapa', (tester) async {
      tracking = _RecordingBloc();
      await pump(
        tester,
        ShareActivityPage(summary: _summary, imageService: service),
      );
      expect(find.byType(ShareBackgroundPicker), findsOneWidget);
      expect(find.bySemanticsLabel('Mapa'), findsNothing);
    });

    // En las pruebas toda petición HTTP falla.
    testWidgets('el mapa real avisa cuando no puede cargar las teselas', (
      tester,
    ) async {
      var loaded = 0;
      var failed = 0;
      // La caché de teselas pide una carpeta al teléfono.
      const paths = MethodChannel('plugins.flutter.io/path_provider');
      final cache = Directory.systemTemp.createTempSync('tiles');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        paths,
        (_) async => cache.path,
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          paths,
          null,
        );
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: SizedBox.fromSize(
            size: ShareActivityCard.size,
            child: ShareRouteMap(
              route: const [LatLng(19.2, -96.95), LatLng(19.201, -96.949)],
              style: MapStyle.normal,
              onLoaded: () => loaded++,
              onError: () => failed++,
            ),
          ),
        ),
      );
      await _until(tester, () => loaded + failed > 0);
      await tester.pumpWidget(const SizedBox.shrink());
      expect((loaded, failed), (0, 1));
    });

    testWidgets('exporta la imagen en 1080 × 1920 y la descarga y comparte', (
      tester,
    ) async {
      tracking = _RecordingBloc();
      await pump(
        tester,
        ShareActivityPage(
          summary: _summary,
          imageService: service,
          random: Random(1),
        ),
      );
      expect(find.text('Continuar'), findsNothing); // abierta desde progreso
      await _until(tester, () => _imageReady(tester));

      await tester.tap(find.byTooltip('Descargar'));
      await _until(tester, () => service.saved != null);

      final size = await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(service.saved!);
        final frame = await codec.getNextFrame();
        return (frame.image.width, frame.image.height);
      });
      expect(size, (1080, 1920));

      await _until(tester, () => _imageReady(tester));
      await tester.tap(find.text('Compartir'));
      await _until(tester, () => service.shared != null);
      expect(tester.takeException(), isNull);
    });
  });
}
