import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/exercise_traker_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart';

import '../helpers/fake_exercise_goals.dart';

// Rediseño de la pantalla de tracking: tarjeta de métricas arriba, panel de
// controles abajo. La lógica de la sesión no cambió: cada botón sigue mandando
// el mismo evento al bloc.

class _FakeUseCase implements IExerciseTrackUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePermissions implements IExercisePermissionService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Bloc que anota los eventos que recibe (sin procesarlos) y deja emitir
/// estados a mano.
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

ThemeData _theme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return ThemeData(
    brightness: brightness,
    extensions: [
      dark ? AppColors.dark : AppColors.light,
      AppSpacing.standard,
      AppFonts.standard,
      AppIconSizes.standard,
      dark ? AppShadows.dark : AppShadows.standard,
    ],
  );
}

const _walkTracking = TrackingExercise(
  selectedType: ExerciseType.walk,
  timeElapsed: Duration(minutes: 3, seconds: 5),
  distance: 250,
  steps: 310,
);
const _walkPaused = ExercisePaused(
  selectedType: ExerciseType.walk,
  timeElapsed: Duration(minutes: 3, seconds: 5),
);

void main() {
  // Se crea dentro de cada prueba (en pumpScreen), no en setUp: setUp corre
  // fuera de la zona de tiempo simulado de testWidgets.
  late _RecordingBloc bloc;

  Future<void> pumpScreen(
    WidgetTester tester, {
    Brightness brightness = Brightness.light,
    ExerciseTrackingState? state,
  }) async {
    bloc = _RecordingBloc();
    addTearDown(bloc.close);
    final goals = goalsBlocWith();
    addTearDown(goals.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme(brightness),
        home: Scaffold(
          body: MultiBlocProvider(
            providers: [
              BlocProvider<ExerciseTrackingBloc>.value(value: bloc),
              BlocProvider<ExerciseGoalsBloc>.value(value: goals),
            ],
            child: Stack(
              children: [
                const Positioned(
                  top: 0,
                  left: 16,
                  right: 16,
                  child: TrackingMetricsCard(),
                ),
                const Positioned(
                  bottom: 8,
                  left: 16,
                  right: 16,
                  child: TrackingBottomControls(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (state != null) {
      bloc.push(state);
      await tester.pumpAndSettle();
    }
  }

  // Las animaciones del panel (200-250 ms) terminan solas.
  Future<void> settle(WidgetTester tester) => tester.pumpAndSettle();

  group('Panel de controles', () {
    testWidgets('sin actividad: solo iniciar, y manda StartExerciseEvent', (
      tester,
    ) async {
      await pumpScreen(tester);

      expect(find.byTooltip('Iniciar'), findsOneWidget);
      expect(find.byTooltip('Pausar'), findsNothing);
      expect(find.byTooltip('Descartar actividad'), findsNothing);
      expect(find.byTooltip('Guardar actividad'), findsNothing);

      await tester.tap(find.byTooltip('Iniciar'));
      expect(bloc.events.single, isA<StartExerciseEvent>());
    });

    testWidgets('en curso: pausar, sin descartar ni guardar', (tester) async {
      await pumpScreen(tester, state: _walkTracking);

      expect(find.byTooltip('Pausar'), findsOneWidget);
      expect(find.byTooltip('Iniciar'), findsNothing);
      expect(find.byTooltip('Descartar actividad'), findsNothing);
      expect(find.byTooltip('Guardar actividad'), findsNothing);

      await tester.tap(find.byTooltip('Pausar'));
      expect(bloc.events.single, isA<PauseExerciseEvent>());
    });

    testWidgets('en pausa: reanudar al centro, descartar y guardar a los '
        'lados', (tester) async {
      await pumpScreen(tester, state: _walkPaused);

      expect(find.byTooltip('Reanudar'), findsOneWidget);
      expect(find.byTooltip('Descartar actividad'), findsOneWidget);
      expect(find.byTooltip('Guardar actividad'), findsOneWidget);

      final left = tester.getCenter(find.byTooltip('Descartar actividad')).dx;
      final middle = tester.getCenter(find.byTooltip('Reanudar')).dx;
      final right = tester.getCenter(find.byTooltip('Guardar actividad')).dx;
      expect(left, lessThan(middle));
      expect(middle, lessThan(right));

      await tester.tap(find.byTooltip('Reanudar'));
      await tester.tap(find.byTooltip('Guardar actividad'));
      expect(bloc.events[0], isA<ResumeExerciseEvent>());
      expect(bloc.events[1], isA<SaveExerciseEvent>());
    });

    testWidgets('el botón central no se mueve al aparecer los laterales', (
      tester,
    ) async {
      await pumpScreen(tester, state: _walkTracking);
      final whileTracking = tester.getCenter(find.byTooltip('Pausar'));

      bloc.push(_walkPaused);
      await tester.pumpAndSettle();

      expect(tester.getCenter(find.byTooltip('Reanudar')), whileTracking);
    });

    testWidgets('descartar pide confirmación y cancelar no descarta', (
      tester,
    ) async {
      await pumpScreen(tester, state: _walkPaused);

      await tester.tap(find.byTooltip('Descartar actividad'));
      await tester.pumpAndSettle();
      expect(find.text('¿Descartar actividad?'), findsOneWidget);
      expect(bloc.events, isEmpty);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(find.text('¿Descartar actividad?'), findsNothing);
      expect(bloc.events, isEmpty);
    });

    testWidgets('confirmar descarta la actividad', (tester) async {
      await pumpScreen(tester, state: _walkPaused);

      await tester.tap(find.byTooltip('Descartar actividad'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Descartar'));
      await tester.pumpAndSettle();

      expect(bloc.events.single, isA<DiscardExerciseEvent>());
    });
  });

  group('Menú plegable de ejercicio', () {
    // El menú se despliega hacia arriba; se cierra al elegir, al tocar fuera o
    // al empezar una actividad.
    testWidgets('sin actividad: plegado, a la izquierda del botón de iniciar', (
      tester,
    ) async {
      await pumpScreen(tester);

      final toggle = tester.getCenter(find.byTooltip('Elegir ejercicio'));
      final start = tester.getCenter(find.byTooltip('Iniciar'));
      expect(toggle.dx, lessThan(start.dx));
      expect(toggle.dy, closeTo(start.dy, 1));

      // Plegado: las opciones no se ven.
      for (final label in ['Caminata', 'Running', 'Ciclismo']) {
        expect(find.text(label), findsNothing, reason: label);
      }
    });

    testWidgets('el botón muestra el ejercicio elegido', (tester) async {
      await pumpScreen(tester);
      expect(find.byIcon(Icons.directions_walk_rounded), findsOneWidget);

      bloc.push(const ExerciseInitial(selectedType: ExerciseType.running));
      await settle(tester);

      expect(find.byIcon(Icons.directions_run_rounded), findsOneWidget);
      expect(find.byIcon(Icons.directions_walk_rounded), findsNothing);
    });

    testWidgets('al tocarlo se despliega hacia arriba con los tres ejercicios', (
      tester,
    ) async {
      await pumpScreen(tester);
      final panelTop = tester.getRect(find.byType(TrackingControlPanel)).top;

      await tester.tap(find.byTooltip('Elegir ejercicio'));
      await settle(tester);

      for (final label in ['Caminata', 'Running', 'Ciclismo']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      // Arriba del panel, no sobre él.
      expect(
        tester.getRect(find.text('Ciclismo')).bottom,
        lessThanOrEqualTo(panelTop),
      );
      // El elegido va marcado.
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('elegir uno manda el evento y pliega el menú', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.byTooltip('Elegir ejercicio'));
      await settle(tester);

      await tester.tap(find.text('Running'));
      await settle(tester);

      final event = bloc.events.single as SelectExerciseTypeEvent;
      expect(event.type, ExerciseType.running);
      expect(find.text('Running'), findsNothing); // plegado otra vez
    });

    testWidgets('tocar el botón otra vez lo pliega', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.byTooltip('Elegir ejercicio'));
      await settle(tester);
      expect(find.text('Running'), findsOneWidget);

      await tester.tap(find.byTooltip('Elegir ejercicio'));
      await settle(tester);

      expect(find.text('Running'), findsNothing);
      expect(bloc.events, isEmpty);
    });

    testWidgets('tocar fuera del menú lo pliega sin elegir nada', (
      tester,
    ) async {
      await pumpScreen(tester);
      await tester.tap(find.byTooltip('Elegir ejercicio'));
      await settle(tester);
      expect(find.text('Running'), findsOneWidget);

      await tester.tapAt(const Offset(20, 300)); // en el "mapa"
      await settle(tester);

      expect(find.text('Running'), findsNothing);
      expect(bloc.events, isEmpty);
    });

    testWidgets('con actividad no hay menú ni botón', (tester) async {
      await pumpScreen(tester, state: _walkTracking);

      expect(find.byTooltip('Elegir ejercicio'), findsNothing);
      expect(find.text('Running'), findsNothing);
    });

    testWidgets('en pausa, en su lugar va descartar', (tester) async {
      await pumpScreen(tester, state: _walkPaused);

      expect(find.byTooltip('Elegir ejercicio'), findsNothing);
      expect(find.byTooltip('Descartar actividad'), findsOneWidget);
    });

    testWidgets('abierto al empezar la actividad se pliega y no reaparece '
        'al terminar', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.byTooltip('Elegir ejercicio'));
      await settle(tester);
      expect(find.text('Running'), findsOneWidget);

      bloc.push(_walkTracking);
      await settle(tester);
      expect(find.text('Running'), findsNothing);

      bloc.push(const ExerciseInitial(selectedType: ExerciseType.walk));
      await settle(tester);

      expect(find.byTooltip('Elegir ejercicio'), findsOneWidget);
      expect(find.text('Running'), findsNothing); // sigue plegado
    });
  });

  group('Tarjeta de métricas', () {
    testWidgets('muestra el cronómetro y NO el ejercicio ni el estado', (
      tester,
    ) async {
      await pumpScreen(tester, state: _walkTracking);

      expect(find.text('03:05'), findsOneWidget);
      // Eso lo dicen el menú de ejercicio y el botón central.
      expect(find.textContaining('En curso'), findsNothing);
      expect(find.textContaining('Caminata ·'), findsNothing);
    });

    testWidgets('sin actividad no hay texto de "listo para comenzar"', (
      tester,
    ) async {
      await pumpScreen(tester);

      expect(find.text('--:--'), findsOneWidget);
      expect(find.textContaining('Listo para comenzar'), findsNothing);
      expect(find.textContaining('Caminata ·'), findsNothing);
    });

    testWidgets('en pausa tampoco hay línea de estado', (tester) async {
      await pumpScreen(tester, state: _walkPaused);

      expect(find.textContaining('Pausado'), findsNothing);
      expect(find.textContaining('Pausa automática'), findsNothing);
    });

    testWidgets('la meta se ve pequeña y sin negrillas', (tester) async {
      await pumpScreen(tester);

      TextStyle? styleOf(String text) {
        TextStyle? found;
        tester.widget<Text>(find.text(text)).textSpan!.visitChildren((span) {
          if (span is TextSpan && span.text == text) {
            found = span.style;
            return false;
          }
          return true;
        });
        return found;
      }

      for (final text in ['Meta: 4000 pasos', '0 pasos · 0%']) {
        final style = styleOf(text);
        expect(style?.fontSize, AppFonts.standard.details, reason: text);
        expect(style?.fontWeight, FontWeight.w400, reason: text);
      }
    });

    testWidgets('la caminata pone los pasos primero, como en el diseño', (
      tester,
    ) async {
      await pumpScreen(tester, state: _walkTracking);

      final steps = tester.getTopLeft(find.text('Pasos')).dx;
      final distance = tester.getTopLeft(find.text('Distancia')).dx;
      final calories = tester.getTopLeft(find.text('Calorías')).dx;
      final cadence = tester.getTopLeft(find.text('Cadencia')).dx;
      expect(steps, lessThan(distance));
      expect(distance, lessThan(calories));
      expect(calories, lessThan(cadence));
    });

    testWidgets('las cuatro métricas caben en una fila aun en pantalla '
        'angosta', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await pumpScreen(
        tester,
        state: const TrackingExercise(
          selectedType: ExerciseType.running,
          timeElapsed: Duration(minutes: 45, seconds: 12),
          distance: 12345,
          speed: 2.2,
          steps: 9000,
          caloriesBurned: 1234,
          cadence: 168,
        ),
      );

      expect(tester.takeException(), isNull);
      for (final label in ['Distancia', 'Ritmo', 'Calorías', 'Cadencia']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('ciclismo muestra tres métricas (sin cadencia)', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        state: const TrackingExercise(
          selectedType: ExerciseType.cycling,
          timeElapsed: Duration(minutes: 5),
          distance: 2000,
          speed: 6,
          caloriesBurned: 90,
        ),
      );

      expect(find.text('Distancia'), findsOneWidget);
      expect(find.text('Velocidad'), findsOneWidget);
      expect(find.text('Calorías'), findsOneWidget);
      expect(find.text('Cadencia'), findsNothing);
    });

    testWidgets('se dibuja sin errores en tema claro y oscuro', (tester) async {
      for (final brightness in Brightness.values) {
        await pumpScreen(
          tester,
          brightness: brightness,
          state: _walkTracking,
        );
        expect(tester.takeException(), isNull, reason: '$brightness');
      }
    });
  });

  group('Botones del mapa', () {
    testWidgets('"mi ubicación" avisa al tocarlo y resalta cuando sigue', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme(Brightness.light),
          home: Scaffold(
            body: Center(
              child: MapActionButton(
                icon: Icons.my_location_rounded,
                tooltip: 'Centrar en mi ubicación',
                highlighted: true,
                onPressed: () => taps++,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byTooltip('Centrar en mi ubicación'));

      expect(taps, 1);
      final icon = tester.widget<Icon>(find.byIcon(Icons.my_location_rounded));
      expect(icon.color, AppColors.light.success);
    });

    testWidgets('el botón de estilo de mapa es circular salvo que se pida '
        'cuadrado', (tester) async {
      Future<ShapeBorder?> shapeOf({BorderRadius? radius}) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: _theme(Brightness.light),
            home: Scaffold(
              body: Center(
                child: MapStyleButton(
                  selectedStyle: MapStyle.normal,
                  onStyleChanged: (_) {},
                  borderRadius: radius,
                ),
              ),
            ),
          ),
        );
        return tester
            .widget<Material>(
              find
                  .descendant(
                    of: find.byType(MapStyleButton),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .shape;
      }

      expect(await shapeOf(), isA<CircleBorder>());
      expect(
        await shapeOf(radius: BorderRadius.circular(14)),
        isA<RoundedRectangleBorder>(),
      );
    });
  });
}
