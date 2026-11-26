// Mapa predeterminado (Perfil > Mapa): el modelo MapStyle, el guardado con
// shared_preferences, el bloc, las ayudas de las pantallas con mapa y la
// sección del Perfil. Se usan SharedPreferences de prueba y un repositorio
// falso; el bloc y la pantalla son los reales.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/data/source/local/preferences/map_preferences_store.dart';
import 'package:salud_ulv_app/src/core/models/map_style.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/map_preferences_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/map/map_style_preference_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/map_preference_section.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/map_preference_helpers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart'
    show mapStyleName;
import 'package:shared_preferences/shared_preferences.dart';

class _FakePreferences implements IMapPreferencesRepo {
  MapStyle style = MapStyle.normal;
  bool failToSave = false;
  bool failToLoad = false;
  int saves = 0;

  /// Mientras exista, guardar espera a que se complete (guardado lento).
  Completer<void>? saveGate;

  @override
  Future<MapStyle> loadMapStyle() async {
    if (failToLoad) throw StateError('no se pudo leer');
    return style;
  }

  @override
  Future<void> saveMapStyle(MapStyle value) async {
    saves++;
    await saveGate?.future;
    if (failToSave) throw StateError('no se pudo guardar');
    style = value;
  }
}

ThemeData _theme() => ThemeData(
  extensions: [
    AppColors.light,
    AppSpacing.standard,
    AppFonts.standard,
    AppIconSizes.standard,
    AppShadows.standard,
  ],
);

MapPreferenceBloc _bloc(_FakePreferences preferences) => MapPreferenceBloc(
  useCase: MapStylePreferenceUseCase(preferences),
);

void main() {
  group('MapStyle', () {
    test('lee el nombre guardado y cualquier otro dato es el mapa normal', () {
      for (final style in MapStyle.values) {
        expect(MapStyle.fromName(style.name), style);
      }
      expect(MapStyle.fromName(null), MapStyle.normal);
      expect(MapStyle.fromName(''), MapStyle.normal);
      expect(MapStyle.fromName('un_estilo_que_ya_no_existe'), MapStyle.normal);
    });

    test('solo los estilos de vmap y maplibre son 3D; solo dos tienen relieve',
        () {
      expect(MapStyle.values.where((style) => style.is3D), [
        MapStyle.vmap3D,
        MapStyle.vmapSatellite3D,
        MapStyle.vmapTerrain3D,
        MapStyle.vmapTerrainSatellite3D,
        MapStyle.maplibre3D,
        MapStyle.maplibreSatellite3D,
      ]);
      expect(MapStyle.values.where((style) => style.hasTerrain), [
        MapStyle.vmapTerrain3D,
        MapStyle.vmapTerrainSatellite3D,
      ]);
    });

    test('tres estilos 3D son satelitales y vuelven al satélite plano', () {
      expect(MapStyle.values.where((style) => style.isSatellite3D), [
        MapStyle.vmapSatellite3D,
        MapStyle.vmapTerrainSatellite3D,
        MapStyle.maplibreSatellite3D,
      ]);
      // Los satelitales caen al satélite plano; todos los demás, al normal.
      for (final style in MapStyle.values) {
        expect(
          style.flatFallback,
          style.isSatellite3D ? MapStyle.satellite : MapStyle.normal,
          reason: '$style',
        );
      }
    });

    test('el relieve y el satélite de los 3D tienen su propio nombre', () {
      expect(mapStyleName(MapStyle.vmapTerrain3D), '3D · Vmap relieve');
      expect(mapStyleName(MapStyle.vmapSatellite3D), '3D · Vmap satélite');
      expect(
        mapStyleName(MapStyle.vmapTerrainSatellite3D),
        '3D · Vmap relieve satélite',
      );
      expect(
        mapStyleName(MapStyle.maplibreSatellite3D),
        '3D · MapLibre satélite',
      );
      final names = MapStyle.values.map(mapStyleName).toSet();
      expect(names, hasLength(MapStyle.values.length), reason: 'sin repetidos');
    });
  });

  group('MapPreferencesStore (shared_preferences)', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('sin nada guardado es el mapa normal', () async {
      expect(await const MapPreferencesStore().loadMapStyle(), MapStyle.normal);
    });

    test('lo guardado se lee igual en la siguiente apertura de la app',
        () async {
      await const MapPreferencesStore().saveMapStyle(MapStyle.vmapTerrain3D);

      // Otro objeto del almacén = otra apertura: se lee de SharedPreferences.
      expect(
        await const MapPreferencesStore().loadMapStyle(),
        MapStyle.vmapTerrain3D,
      );
      final preferences = await SharedPreferences.getInstance();
      expect(
        preferences.getString(MapPreferencesStore.mapStyleKey),
        'vmapTerrain3D',
      );
    });

    test('un valor guardado que ya no existe se lee como el mapa normal',
        () async {
      SharedPreferences.setMockInitialValues({
        MapPreferencesStore.mapStyleKey: 'mapa_retirado',
      });

      expect(await const MapPreferencesStore().loadMapStyle(), MapStyle.normal);
    });

    test('cada estilo se guarda y se lee', () async {
      for (final style in MapStyle.values) {
        await const MapPreferencesStore().saveMapStyle(style);
        expect(await const MapPreferencesStore().loadMapStyle(), style);
      }
    });
  });

  group('MapPreferenceBloc', () {
    late _FakePreferences preferences;
    late MapPreferenceBloc bloc;
    late List<MapPreferenceState> states;

    // El bloc se crea dentro de cada prueba (no en setUp): setUp corre fuera
    // de la zona de tiempo simulado y los eventos de un bloc creado ahí se
    // entregarían a destiempo.
    void createBloc() {
      bloc = _bloc(preferences);
      states = [];
      bloc.stream.listen(states.add);
      addTearDown(bloc.close);
    }

    setUp(() => preferences = _FakePreferences());

    test('empieza en el mapa normal sin haber leído nada', () {
      createBloc();
      expect(bloc.state, isA<MapPreferenceInitial>());
      expect(bloc.state.style, MapStyle.normal);
    });

    test('al cargar toma el estilo guardado', () async {
      preferences.style = MapStyle.maplibre3D;
      createBloc();

      bloc.add(const LoadMapPreferenceEvent());
      await pumpEventQueue();

      expect(bloc.state, isA<MapPreferenceLoaded>());
      expect(bloc.state.style, MapStyle.maplibre3D);
    });

    test('si no se puede leer queda el mapa normal y no falla', () async {
      preferences.failToLoad = true;
      createBloc();

      bloc.add(const LoadMapPreferenceEvent());
      await pumpEventQueue();

      expect(bloc.state.style, MapStyle.normal);
      expect(bloc.state, isA<MapPreferenceLoaded>());
    });

    test('cambiar guarda el estilo, avisa y queda como vigente', () async {
      createBloc();

      bloc.add(const ChangeMapPreferenceEvent(MapStyle.vmapTerrain3D));
      await pumpEventQueue();

      expect(preferences.style, MapStyle.vmapTerrain3D);
      expect(states, [
        isA<MapPreferenceChanged>().having(
          (s) => s.style,
          'style',
          MapStyle.vmapTerrain3D,
        ),
        isA<MapPreferenceLoaded>().having(
          (s) => s.style,
          'style',
          MapStyle.vmapTerrain3D,
        ),
      ]);
    });

    test('elegir el mismo estilo no guarda ni avisa', () async {
      preferences.style = MapStyle.satellite;
      createBloc();
      bloc.add(const LoadMapPreferenceEvent());
      await pumpEventQueue();
      states.clear();

      bloc.add(const ChangeMapPreferenceEvent(MapStyle.satellite));
      await pumpEventQueue();

      expect(preferences.saves, 0);
      expect(states, isEmpty);
    });

    test('si no se pudo guardar avisa y deja el estilo anterior', () async {
      preferences.style = MapStyle.dark;
      createBloc();
      bloc.add(const LoadMapPreferenceEvent());
      await pumpEventQueue();
      states.clear();

      preferences.failToSave = true;
      bloc.add(const ChangeMapPreferenceEvent(MapStyle.vmap3D));
      await pumpEventQueue();

      expect(preferences.style, MapStyle.dark);
      expect(states.first, isA<MapPreferenceFailed>());
      expect(states.first.style, MapStyle.dark);
      expect(bloc.state, isA<MapPreferenceLoaded>());
      expect(bloc.state.style, MapStyle.dark);

      // Y puede volver a intentarlo.
      preferences.failToSave = false;
      bloc.add(const ChangeMapPreferenceEvent(MapStyle.vmap3D));
      await pumpEventQueue();
      expect(bloc.state.style, MapStyle.vmap3D);
    });

    test('un segundo cambio mientras se guarda el primero no hace nada',
        () async {
      final gate = Completer<void>();
      preferences.saveGate = gate; // guardado lento
      createBloc();

      bloc
        ..add(const ChangeMapPreferenceEvent(MapStyle.hybrid))
        ..add(const ChangeMapPreferenceEvent(MapStyle.minimal));
      await pumpEventQueue();
      expect(preferences.saves, 1, reason: 'el segundo se ignoró');

      gate.complete();
      await pumpEventQueue();

      expect(preferences.saves, 1);
      expect(bloc.state.style, MapStyle.hybrid);

      // Ya guardado, un nuevo cambio sí se acepta.
      bloc.add(const ChangeMapPreferenceEvent(MapStyle.minimal));
      await pumpEventQueue();
      expect(bloc.state.style, MapStyle.minimal);
    });
  });

  group('ayudas de las pantallas con mapa', () {
    testWidgets('sin bloc en el árbol: mapa normal y nada que escuchar',
        (tester) async {
      MapStyle? preferred;
      Widget? listener;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              preferred = preferredMapStyle(context);
              listener = mapPreferenceBlocListener(context, onChanged: (_) {});
              return const SizedBox();
            },
          ),
        ),
      );

      expect(preferred, MapStyle.normal);
      expect(listener, isNull);
    });

    testWidgets('con bloc: da el estilo vigente y avisa de cada cambio', (
      tester,
    ) async {
      final preferences = _FakePreferences()..style = MapStyle.vmap3D;
      final bloc = _bloc(preferences);
      addTearDown(bloc.close);

      final changes = <MapStyle>[];
      MapStyle? preferred;
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<MapPreferenceBloc>.value(
            value: bloc,
            child: Builder(
              builder: (context) {
                preferred = preferredMapStyle(context);
                return MultiBlocProvider(
                  providers: [
                    ?mapPreferenceBlocListener(context, onChanged: changes.add),
                  ],
                  child: const SizedBox(),
                );
              },
            ),
          ),
        ),
      );
      expect(preferred, MapStyle.normal, reason: 'aún no se leyó lo guardado');

      // Terminar de leer lo guardado también se avisa: así una pantalla ya
      // abierta toma el estilo cuando llega.
      bloc.add(const LoadMapPreferenceEvent());
      await tester.pump();
      expect(changes, [MapStyle.vmap3D]);

      bloc.add(const ChangeMapPreferenceEvent(MapStyle.satellite));
      await tester.pump();
      expect(changes, [MapStyle.vmap3D, MapStyle.satellite]);
    });
  });

  group('Perfil > Mapa', () {
    late _FakePreferences preferences;
    late MapPreferenceBloc bloc;

    Future<void> pumpSection(WidgetTester tester) async {
      bloc = _bloc(preferences)..add(const LoadMapPreferenceEvent());
      addTearDown(bloc.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(),
          home: Scaffold(
            body: BlocProvider<MapPreferenceBloc>.value(
              value: bloc,
              child: const SingleChildScrollView(child: MapPreferenceSection()),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    setUp(() => preferences = _FakePreferences());

    testWidgets('muestra el mapa vigente en el subtítulo', (tester) async {
      preferences.style = MapStyle.dark;
      await pumpSection(tester);

      expect(find.text('Mapa'), findsOneWidget);
      expect(find.text('Mapa predeterminado'), findsOneWidget);
      expect(find.textContaining('Oscuro'), findsOneWidget);
    });

    testWidgets('el menú trae todos los estilos, incluido el relieve de vmap',
        (tester) async {
      await pumpSection(tester);

      await tester.tap(find.text('Mapa predeterminado'));
      await tester.pumpAndSettle();

      for (final style in MapStyle.values) {
        // El estilo vigente también está en el subtítulo: basta con que esté.
        expect(
          find.text(mapStyleName(style)),
          findsWidgets,
          reason: mapStyleName(style),
        );
      }
      expect(find.text('3D · Vmap relieve'), findsOneWidget);
    });

    testWidgets('elegir un estilo lo guarda y lo confirma', (tester) async {
      await pumpSection(tester);

      await tester.tap(find.text('Mapa predeterminado'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3D · Vmap relieve'));
      await tester.pumpAndSettle();

      expect(preferences.style, MapStyle.vmapTerrain3D);
      expect(
        find.textContaining('Mapa predeterminado: 3D · Vmap relieve'),
        findsOneWidget,
        reason: 'aviso de confirmación',
      );
      expect(find.textContaining('3D · Vmap relieve ·'), findsOneWidget);
    });

    testWidgets('si no se pudo guardar lo dice y deja el mapa anterior',
        (tester) async {
      preferences.failToSave = true;
      await pumpSection(tester);

      await tester.tap(find.text('Mapa predeterminado'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3D · MapLibre'));
      await tester.pumpAndSettle();

      expect(find.textContaining('No se pudo guardar el mapa'), findsOneWidget);
      expect(find.textContaining('Normal ·'), findsOneWidget);
    });
  });
}
