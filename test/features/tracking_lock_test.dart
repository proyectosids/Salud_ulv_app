import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/bottom_bar_bloc/bottom_bar_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/tracking_lock.dart';

// Bloqueo de la pantalla de tracking: mientras hay una actividad y se ve esa
// pestaña, no se puede salir (barra oculta, sin deslizar, sin "atrás").

class _FakeUseCase implements IExerciseTrackUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePermissions implements IExercisePermissionService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Bloc que deja emitir estados a mano (emit es protegido).
class _TestBloc extends ExerciseTrackingBloc {
  _TestBloc()
    : super(
        usecases: {for (final t in ExerciseType.values) t: _FakeUseCase()},
        permissionService: _FakePermissions(),
      );

  void push(ExerciseTrackingState state) => emit(state);
}

const _tracking = TrackingExercise(
  selectedType: ExerciseType.walk,
  timeElapsed: Duration(minutes: 3),
);
const _paused = ExercisePaused(
  selectedType: ExerciseType.walk,
  timeElapsed: Duration(minutes: 3),
);
const _idle = ExerciseInitial(selectedType: ExerciseType.walk);

void main() {
  const trackingTab = 1;

  group('TrackingLockScope', () {
    // Los blocs se crean DENTRO de cada prueba (no en setUp): setUp corre fuera
    // de la zona de tiempo simulado de testWidgets y los eventos internos de
    // un bloc creado ahí se entregarían a destiempo.
    late _TestBloc tracking;
    late BottomBarBloc bottomBar;

    Future<void> pumpScope(WidgetTester tester, {int tab = trackingTab}) {
      tracking = _TestBloc();
      bottomBar = BottomBarBloc(initialIndex: trackingTab);
      addTearDown(tracking.close);
      addTearDown(bottomBar.close);

      return tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseTrackingBloc>.value(value: tracking),
            BlocProvider<BottomBarBloc>.value(value: bottomBar),
          ],
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: TrackingLockScope(
              trackingTabIndex: tab,
              builder: (context, locked) => Text(locked ? 'locked' : 'free'),
            ),
          ),
        ),
      );
    }

    testWidgets('sin actividad no hay bloqueo', (tester) async {
      await pumpScope(tester);

      expect(find.text('free'), findsOneWidget);
    });

    testWidgets('con la actividad en curso viendo tracking: bloqueada', (
      tester,
    ) async {
      await pumpScope(tester);

      tracking.push(_tracking);
      await tester.pumpAndSettle();

      expect(find.text('locked'), findsOneWidget);
    });

    testWidgets('en pausa sigue bloqueada (hasta guardar o descartar)', (
      tester,
    ) async {
      await pumpScope(tester);

      tracking.push(_tracking);
      await tester.pumpAndSettle();
      tracking.push(_paused);
      await tester.pumpAndSettle();

      expect(find.text('locked'), findsOneWidget);
    });

    testWidgets('al terminar (guardar, descartar o detención) se libera', (
      tester,
    ) async {
      await pumpScope(tester);
      tracking.push(_paused);
      await tester.pumpAndSettle();
      expect(find.text('locked'), findsOneWidget);

      tracking.push(_idle);
      await tester.pumpAndSettle();

      expect(find.text('free'), findsOneWidget);
    });

    testWidgets('una actividad iniciada viendo otra pestaña no la bloquea', (
      tester,
    ) async {
      await pumpScope(tester);
      bottomBar.add(ChangeSelectedIndex(0));
      await tester.pumpAndSettle();

      tracking.push(_tracking); // p. ej. caminata automática
      await tester.pumpAndSettle();

      expect(find.text('free'), findsOneWidget);

      // Al llegar a la pestaña de tracking, queda bloqueada.
      bottomBar.add(ChangeSelectedIndex(trackingTab));
      await tester.pumpAndSettle();
      expect(find.text('locked'), findsOneWidget);
    });

    testWidgets('un rol sin pestaña de tracking nunca se bloquea', (
      tester,
    ) async {
      await pumpScope(tester, tab: -1);

      tracking.push(_tracking);
      await tester.pumpAndSettle();

      expect(find.text('free'), findsOneWidget);
    });

    testWidgets('sin pestaña de tracking no necesita los blocs', (
      tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TrackingLockScope(
            trackingTabIndex: -1,
            builder: (context, locked) => Text(locked ? 'locked' : 'free'),
          ),
        ),
      );

      expect(find.text('free'), findsOneWidget);
    });
  });

  group('CollapsibleBar', () {
    var taps = 0;

    setUp(() => taps = 0);

    Widget app({required bool collapsed}) {
      return MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const Expanded(child: SizedBox.expand()),
              CollapsibleBar(
                collapsed: collapsed,
                child: SizedBox(
                  height: 80,
                  child: Center(
                    child: ElevatedButton(
                      onPressed: () => taps++,
                      child: const Text('Barra'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    testWidgets('visible: ocupa su alto y recibe toques', (tester) async {
      await tester.pumpWidget(app(collapsed: false));

      expect(tester.getSize(find.byType(CollapsibleBar)).height, 80);
      await tester.tap(find.text('Barra'));
      expect(taps, 1);
    });

    testWidgets('oculta: no ocupa espacio, no recibe toques ni se lee', (
      tester,
    ) async {
      await tester.pumpWidget(app(collapsed: false));
      await tester.pumpWidget(app(collapsed: true));
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(CollapsibleBar)).height, 0);
      await tester.tap(find.text('Barra'), warnIfMissed: false);
      expect(taps, 0);
      // Los lectores de pantalla tampoco lo leen mientras está oculto.
      final hidden = tester.widget<ExcludeSemantics>(
        find
            .descendant(
              of: find.byType(CollapsibleBar),
              matching: find.byType(ExcludeSemantics),
            )
            .first,
      );
      expect(hidden.excluding, isTrue);
    });

    testWidgets('al volver a mostrarse recupera su alto y sus toques', (
      tester,
    ) async {
      await tester.pumpWidget(app(collapsed: true));
      await tester.pumpAndSettle();

      await tester.pumpWidget(app(collapsed: false));
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(CollapsibleBar)).height, 80);
      await tester.tap(find.text('Barra'));
      expect(taps, 1);
    });

    testWidgets('mientras se oculta (aún visible a medias) ya no recibe '
        'toques', (tester) async {
      // El botón va arriba de la barra: sigue a la vista a mitad de la
      // animación, que es cuando un toque cambiaría de pestaña.
      Widget topButton({required bool collapsed}) => MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const Expanded(child: SizedBox.expand()),
              CollapsibleBar(
                collapsed: collapsed,
                child: SizedBox(
                  height: 80,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ElevatedButton(
                      onPressed: () => taps++,
                      child: const Text('Barra'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

      await tester.pumpWidget(topButton(collapsed: false));
      await tester.pumpWidget(topButton(collapsed: true));
      await tester.pump(const Duration(milliseconds: 60));

      // El botón sigue a la vista dentro de la barra a medio ocultar.
      final bar = tester.getRect(find.byType(CollapsibleBar));
      expect(bar.height, inExclusiveRange(0, 80));
      expect(bar.contains(tester.getCenter(find.text('Barra'))), isTrue);

      await tester.tap(find.text('Barra'), warnIfMissed: false);

      expect(taps, 0);
      await tester.pumpAndSettle();
    });

    testWidgets('el ocultado es una animación, no un salto', (tester) async {
      await tester.pumpWidget(app(collapsed: false));

      await tester.pumpWidget(app(collapsed: true));
      await tester.pump(const Duration(milliseconds: 100));

      final midway = tester.getSize(find.byType(CollapsibleBar)).height;
      expect(midway, greaterThan(0));
      expect(midway, lessThan(80));
    });
  });
}
