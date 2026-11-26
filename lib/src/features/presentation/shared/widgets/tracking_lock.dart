import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/bottom_bar_bloc/bottom_bar_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';

// Bloqueo de la pantalla de tracking (archivo nuevo).
//
// Mientras hay una actividad (en curso o en pausa) y se está viendo la pantalla
// de tracking, no se puede salir de ella: se oculta la barra inferior, no se
// puede deslizar a otras pestañas y se bloquea "atrás". Se libera al guardar o
// descartar la actividad, o si la supervisión de UC-202 la detiene sola.
// MainWrapper usa estas dos piezas; están aquí para poder probarlas sin armar
// toda la app.

/// Calcula si la pantalla de tracking está bloqueada y se lo pasa a [builder].
///
/// Está bloqueada cuando hay una actividad ([ActiveExerciseState]) Y la
/// pestaña visible es la de tracking. Si la actividad empezó sola (modo
/// automático) mientras la persona veía otra pestaña, esa pestaña no se
/// bloquea: el bloqueo aplica al llegar a la de tracking.
class TrackingLockScope extends StatelessWidget {
  const TrackingLockScope({
    super.key,
    required this.trackingTabIndex,
    required this.builder,
  });

  /// Posición de la pestaña de tracking entre las del rol. Negativo = el rol no
  /// la tiene (p. ej. administrador) y nunca hay bloqueo.
  final int trackingTabIndex;

  final Widget Function(BuildContext context, bool locked) builder;

  @override
  Widget build(BuildContext context) {
    if (trackingTabIndex < 0) return builder(context, false);

    return BlocSelector<ExerciseTrackingBloc, ExerciseTrackingState, bool>(
      selector: (state) => state is ActiveExerciseState,
      builder: (context, hasActivity) => BlocSelector<BottomBarBloc, int, bool>(
        selector: (selectedIndex) => selectedIndex == trackingTabIndex,
        builder: (context, onTrackingTab) =>
            builder(context, hasActivity && onTrackingTab),
      ),
    );
  }
}

/// Aviso que la pantalla de tracking manda hacia arriba (hasta MainWrapper)
/// cuando muestra un mapa 3D, para que se desactive el deslizamiento entre
/// pestañas mientras esa pestaña esté a la vista.
///
/// CAMBIO (mapas 3D): los mapas 3D leen los toques sin competir con el
/// PageView de las pestañas, y un arrastre horizontal sobre el mapa terminaba
/// cambiando de pestaña. El mapa plano (flutter_map) no tiene el problema
/// porque compite por el gesto. Con la pantalla bloqueada por una actividad ya
/// no se desliza (ver TrackingLockScope); esto hace lo mismo, solo para el
/// deslizamiento, mientras la pestaña de tracking muestra un mapa 3D. La barra
/// inferior sigue funcionando para cambiar de pestaña.
///
/// Sin un [TrackingMapSwipeGuard] arriba (pruebas) nadie lo escucha y no pasa
/// nada.
class TrackingMapCapturesSwipesNotification extends Notification {
  const TrackingMapCapturesSwipesNotification(this.captures);

  /// true = hay un mapa 3D en la pantalla de tracking; false = ya no.
  final bool captures;
}

/// Escucha [TrackingMapCapturesSwipesNotification] y le dice a [builder] si el
/// deslizamiento entre pestañas debe estar desactivado por un mapa 3D: cuando
/// la pantalla de tracking avisó que muestra uno Y esa es la pestaña visible.
///
/// A diferencia de [TrackingLockScope] (actividad en curso), esto NO oculta la
/// barra inferior ni bloquea "atrás": solo evita que un arrastre sobre el mapa
/// cambie de pestaña.
class TrackingMapSwipeGuard extends StatefulWidget {
  const TrackingMapSwipeGuard({
    super.key,
    required this.trackingTabIndex,
    required this.builder,
  });

  /// Posición de la pestaña de tracking entre las del rol. Negativo = el rol no
  /// la tiene y nunca se desactiva el deslizamiento.
  final int trackingTabIndex;

  final Widget Function(BuildContext context, bool mapCapturesSwipes) builder;

  @override
  State<TrackingMapSwipeGuard> createState() => _TrackingMapSwipeGuardState();
}

class _TrackingMapSwipeGuardState extends State<TrackingMapSwipeGuard> {
  // Lo último que avisó la pantalla de tracking.
  bool _trackingShowsMap3D = false;

  bool _onNotification(TrackingMapCapturesSwipesNotification notification) {
    if (notification.captures != _trackingShowsMap3D) {
      setState(() => _trackingShowsMap3D = notification.captures);
    }
    // Es para este guardián: no sigue subiendo.
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<TrackingMapCapturesSwipesNotification>(
      onNotification: _onNotification,
      child: widget.trackingTabIndex < 0
          ? widget.builder(context, false)
          : BlocSelector<BottomBarBloc, int, bool>(
              selector: (selectedIndex) =>
                  selectedIndex == widget.trackingTabIndex,
              builder: (context, onTrackingTab) =>
                  widget.builder(context, onTrackingTab && _trackingShowsMap3D),
            ),
    );
  }
}

/// Oculta [child] con una animación de altura mientras [collapsed]. Mientras
/// está oculto no recibe toques ni lo leen los lectores de pantalla.
class CollapsibleBar extends StatelessWidget {
  const CollapsibleBar({
    super.key,
    required this.collapsed,
    required this.child,
    this.duration = const Duration(milliseconds: 250),
  });

  final bool collapsed;
  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedAlign(
        alignment: Alignment.topCenter,
        heightFactor: collapsed ? 0 : 1,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: IgnorePointer(
          ignoring: collapsed,
          child: ExcludeSemantics(excluding: collapsed, child: child),
        ),
      ),
    );
  }
}
