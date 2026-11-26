// Mapas 3D y pestañas: mientras la pantalla de tracking muestra un mapa 3D y es
// la pestaña visible, no se desliza entre pestañas (un arrastre horizontal
// sobre el mapa cambiaba de pestaña). Es solo el deslizamiento: la barra
// inferior sigue cambiando de pestaña.

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/bottom_bar_bloc/bottom_bar_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/tracking_lock.dart';

/// Hace lo que la pantalla de tracking: avisa si muestra un mapa 3D.
class _FakeTrackingPage extends StatefulWidget {
  const _FakeTrackingPage();

  @override
  State<_FakeTrackingPage> createState() => _FakeTrackingPageState();
}

class _FakeTrackingPageState extends State<_FakeTrackingPage> {
  bool _is3D = false;

  void _notify() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        TrackingMapCapturesSwipesNotification(_is3D).dispatch(context);
      }
    });
  }

  void _set3D(bool value) {
    setState(() => _is3D = value);
    _notify();
  }

  // Igual que la pantalla real: al crearse avisa con qué mapa abre.
  @override
  void initState() {
    super.initState();
    _notify();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: () => _set3D(!_is3D),
        child: Text(_is3D ? 'mapa 3D' : 'mapa plano'),
      ),
    );
  }
}

void main() {
  const trackingTab = 1;

  late BottomBarBloc bottomBar;
  late PageController controller;

  // PageView de tres pestañas: la del medio es la de tracking.
  Future<void> pumpTabs(WidgetTester tester, {int trackingIndex = trackingTab}) {
    bottomBar = BottomBarBloc(initialIndex: trackingTab);
    controller = PageController(initialPage: trackingTab);
    addTearDown(bottomBar.close);
    addTearDown(controller.dispose);

    return tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<BottomBarBloc>.value(
          value: bottomBar,
          child: TrackingMapSwipeGuard(
            trackingTabIndex: trackingIndex,
            builder: (context, mapCapturesSwipes) => PageView(
              controller: controller,
              onPageChanged: (index) => bottomBar.add(ChangeSelectedIndex(index)),
              physics: mapCapturesSwipes
                  ? const NeverScrollableScrollPhysics()
                  : null,
              children: const [
                Center(child: Text('inicio')),
                _FakeTrackingPage(),
                Center(child: Text('perfil')),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> swipeLeft(WidgetTester tester) async {
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1500);
    await tester.pumpAndSettle();
  }

  testWidgets('con un mapa plano se puede deslizar a otra pestaña', (
    tester,
  ) async {
    await pumpTabs(tester);

    await swipeLeft(tester);

    expect(find.text('perfil'), findsOneWidget);
  });

  testWidgets('con un mapa 3D en la pestaña de tracking no se desliza', (
    tester,
  ) async {
    await pumpTabs(tester);
    await tester.tap(find.text('mapa plano')); // la pantalla pasa a 3D
    await tester.pumpAndSettle();

    await swipeLeft(tester);

    expect(find.text('mapa 3D'), findsOneWidget, reason: 'sigue en tracking');
    expect(find.text('perfil'), findsNothing);
    expect(controller.page, trackingTab.toDouble());
  });

  testWidgets('la barra inferior sí cambia de pestaña con el mapa 3D', (
    tester,
  ) async {
    await pumpTabs(tester);
    await tester.tap(find.text('mapa plano'));
    await tester.pumpAndSettle();

    // Lo que hace MainWrapper al tocar la barra.
    controller.jumpToPage(2);
    await tester.pumpAndSettle();

    expect(find.text('perfil'), findsOneWidget);
  });

  testWidgets('al volver a un mapa plano se vuelve a poder deslizar', (
    tester,
  ) async {
    await pumpTabs(tester);
    await tester.tap(find.text('mapa plano'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('mapa 3D')); // de vuelta a plano
    await tester.pumpAndSettle();

    await swipeLeft(tester);

    expect(find.text('perfil'), findsOneWidget);
  });

  testWidgets('un mapa 3D en tracking no bloquea otras pestañas', (
    tester,
  ) async {
    await pumpTabs(tester);
    await tester.tap(find.text('mapa plano'));
    await tester.pumpAndSettle();

    // La persona está en otra pestaña (inicio): el aviso de tracking no la
    // bloquea.
    bottomBar.add(ChangeSelectedIndex(0));
    controller.jumpToPage(0);
    await tester.pumpAndSettle();

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1500);
    await tester.pumpAndSettle();

    expect(controller.page, trackingTab.toDouble(), reason: 'llegó a tracking');
    // La pantalla de tracking se creó de nuevo y avisó con qué mapa abre (el
    // plano): el aviso viejo del 3D ya no cuenta y se puede seguir deslizando.
    expect(find.text('mapa plano'), findsOneWidget);
    await swipeLeft(tester);
    expect(find.text('perfil'), findsOneWidget);
  });

  testWidgets('un rol sin pestaña de tracking nunca se bloquea', (tester) async {
    await pumpTabs(tester, trackingIndex: -1);
    await tester.tap(find.text('mapa plano'));
    await tester.pumpAndSettle();

    await swipeLeft(tester);

    expect(find.text('perfil'), findsOneWidget);
  });
}
