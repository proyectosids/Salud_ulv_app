// ============================================================
// MAIN WRAPPER (SOLO LÓGICA)
// ============================================================
//
// CAMBIOS (aviso de actualización):
// - AppUpdateGate envuelve la pantalla principal: si la tienda tiene una
//   versión nueva, ofrece actualizar.
//
// CAMBIOS (recordatorio de ejercicio):
// - MotivationReminderGate mantiene programado el mensaje diario (solo cuentas
//   de Miembro).
// - Al tocar la notificación se abre la pestaña Actividades: se cierran las
//   pantallas que haya encima (salvo con una actividad en curso o en pausa,
//   para no cerrar su resumen).
//
// CAMBIOS (UC-401, grupos):
// - Nueva cuarta pestaña "Grupos" (MemberGroupPage) en las pestañas del rol
//   Miembro. Invitado y Administrador no cambian.
//
// CAMBIOS (rediseño de la barra de navegación):
// - SEPARACIÓN: todo el widget visual de la barra (BottomNavBar y SideNavBar)
//   y los modelos RoleTab / NavBarWidget / NavigationEntry / enums se movieron
//   a `shared/widgets/main_nav_bar.dart`. Aquí queda la lógica: BLoC de rol,
//   BottomBarBloc, PageController, pestaña inicial y definición de pestañas
//   por rol ([tabsForRole]).
// - PESTAÑA INICIAL: nuevo parámetro [MainWrapper.initialIndex] (número de la
//   pestaña del rol, 0 = primera). Si queda fuera de rango se ajusta al rango
//   válido. Antes siempre abría en la primera.
// - MODO DE LA BARRA: nuevo parámetro [MainWrapper.floatingNavigation].
//   false (por defecto) = ESTÁTICA: la barra va en un Column debajo del
//   PageView y ocupa su espacio (comportamiento original).
//   true = FLOTANTE: la barra va en un Stack ENCIMA de las pantallas; las
//   páginas reciben el espacio que tapa como padding inferior de MediaQuery
//   para que listas y SafeArea no queden ocultas. Solo Miembro/Invitado.
// - INTEGRACIÓN (modo estático): se quita la franja vacía sobre la barra y el
//   contenido se desvanece en su borde inferior ([fadeContentEdge]) en vez de
//   cortarse de golpe.
// - TRANSPARENCIA: nuevo parámetro [MainWrapper.transparentNavigation]
//   (false = barra sólida, true = cristal con desenfoque).
// - El PageController ahora se crea cuando se conoce el rol (para validar el
//   índice inicial contra el número real de pestañas).
// - Se eliminó la variable sin uso `showFab` y los imports sin uso.
// - La barra lateral del Administrador conserva su diseño y comportamiento.
//
// CAMBIOS (bloqueo de la pantalla de tracking):
// - Mientras hay una actividad (en curso o en pausa) y se ve la pestaña de
//   tracking, la pantalla queda BLOQUEADA hasta guardar o descartar: se oculta
//   la barra inferior (CollapsibleBar), se desactiva el deslizamiento entre
//   pestañas (physics) y se bloquea "atrás" (PopScope) avisando con un mensaje.
//   Lo calcula TrackingLockScope (shared/widgets/tracking_lock.dart).
// - Si una caminata automática empieza mientras se ve otra pestaña, esa pestaña
//   NO se bloquea; el bloqueo aplica al llegar a la de tracking.
// - El administrador no tiene pestaña de tracking: nada cambia para él.
//
// CAMBIOS (mapas 3D):
// - Un arrastre horizontal sobre un mapa 3D cambiaba de pestaña (los mapas 3D
//   leen los toques sin competir con el PageView). Mientras la pestaña de
//   tracking esté a la vista y muestre un mapa 3D, el deslizamiento entre
//   pestañas se desactiva, igual que con la pantalla bloqueada pero SIN ocultar
//   la barra ni bloquear "atrás": la barra inferior sigue cambiando de pestaña.
//   La pantalla de tracking lo avisa con TrackingMapCapturesSwipesNotification
//   y TrackingMapSwipeGuard (shared/widgets/tracking_lock.dart) lo traduce; se
//   aplica en [_mainWrapperBody].

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // encabezado con degradado
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:salud_ulv_app/src/core/models/roles.dart';
import 'package:salud_ulv_app/src/core/usecase/auth/check_auth_usecase.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/data/source/token/token.dart';
import 'package:salud_ulv_app/src/core/data/source/token/token_storage.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/user_repo.dart';

import 'package:salud_ulv_app/src/features/presentation/bloc/auth_bloc/auth_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/auth_bloc/auth_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/auth_bloc/auth_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/bottom_bar_bloc/bottom_bar_bloc.dart';
// Recordatorio de ejercicio.
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/motivation_reminder_gate.dart';
import 'package:salud_ulv_app/src/features/services/local_notifications.dart';
import 'package:salud_ulv_app/src/features/services/motivation_reminder_factory.dart';

import 'package:salud_ulv_app/src/core/data/source/local/preferences/onboarding_store.dart'; // ONBOARDING
import 'package:salud_ulv_app/src/core/usecase/onboarding/onboarding_usecase.dart'; // ONBOARDING
import 'package:salud_ulv_app/src/features/presentation/screens/onboarding/onboarding_overlay.dart'; // ONBOARDING
import 'package:salud_ulv_app/src/features/presentation/screens/admin/anthropometrics/main_screen.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/groups/member_group_main_page.dart'; // UC-401
import 'package:salud_ulv_app/src/features/presentation/screens/users/exercise tracking/exercise_tracking_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/home_member.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/profile_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/main_records_page.dart';

import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/anthro_sync_notice.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/app_update_gate.dart'; // actualización
import 'package:salud_ulv_app/src/features/services/app_update_factory.dart'; // actualización
import 'package:salud_ulv_app/src/features/services/anthro_sync_service.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/main_nav_bar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/tracking_lock.dart';

// ============================================================
// MAIN WRAPPER
// ============================================================

class MainWrapper extends StatelessWidget {
  const MainWrapper({
    super.key,
    this.fullNavigationSpace = false,
    this.initialIndex = 0,
    this.transparentNavigation = false,
    this.floatingNavigation = false,
    this.fadeContentEdge = true,
  });

  /// true: el navegador ocupa todo su espacio disponible.
  ///
  /// false: el navegador conserva márgenes y esquinas redondeadas.
  final bool fullNavigationSpace;

  /// Número de la pestaña con la que se abre (0 = primera).
  ///
  /// Se cuenta sobre las pestañas del rol del usuario. Si está fuera de
  /// rango se usa la más cercana válida.
  final int initialIndex;

  /// true: la barra inferior usa fondo transparente tipo cristal.
  /// Solo se nota con [floatingNavigation] (si es estática no hay contenido
  /// detrás que desenfocar).
  final bool transparentNavigation;

  /// false (por defecto): barra estática, ocupa su espacio debajo de las
  /// pantallas. true: barra flotante encima de las pantallas.
  final bool floatingNavigation;

  /// Solo en modo estático: true (por defecto) desvanece el borde inferior
  /// del contenido hacia el fondo para que no se corte de golpe sobre la
  /// barra.
  final bool fadeContentEdge;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => BottomBarBloc(
            initialIndex: initialIndex < 0 ? 0 : initialIndex,
          ),
        ),
        BlocProvider(
          create: (context) => CheckRoleBLoc(
            checkAuthUseCase: CheckAuthUsecase(
              TokenStorage(),
              TokenHandler(),
              CurrentUserSession(),
              UserLocalRepo(),
            ),
          ),
        ),
      ],
      // CAMBIO (envío de antropométricos): al entrar se envía lo pendiente y se
      // muestra el aviso, en cualquier pestaña.
      // CAMBIO (aviso de actualización).
      child: AppUpdateGate(
        useCase: createCheckAppUpdateUseCase(),
        child: AnthroSyncNotice(
          takeNoticeUsecase: createTakeAnthroSharedNoticeUseCase(),
          sync: syncAnthroNow,
          syncFinished: anthroSyncFinished,
          // CAMBIO (onboarding): la bienvenida va encima de las pantallas y de la
          // barra, solo para el rol Miembro y justo después de registrarse.
          child: BlocBuilder<CheckRoleBLoc, AuthState>(
            // CAMBIO (recordatorio de ejercicio): lo programado sigue al rol.
            builder: (context, state) => MotivationReminderGate(
              isMember: state is CheckAuthenticated
                  ? state.role == UserRole.member
                  : null,
              sync: createMotivationReminderUseCase().sync,
              child: OnboardingOverlay(
                useCase: OnboardingUseCase(
                  const OnboardingStore(),
                  CurrentUserSession(),
                  UserLocalRepo(),
                ),
                enabled:
                    state is CheckAuthenticated && state.role == UserRole.member,
                child: _MainWrapper(
                  fullNavigationSpace: fullNavigationSpace,
                  initialIndex: initialIndex,
                  transparentNavigation: transparentNavigation,
                  floatingNavigation: floatingNavigation,
                  fadeContentEdge: fadeContentEdge,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}


// ============================================================
// MAIN WRAPPER STATE
// ============================================================

class _MainWrapper extends StatefulWidget {
  const _MainWrapper({
    required this.fullNavigationSpace,
    required this.initialIndex,
    required this.transparentNavigation,
    required this.floatingNavigation,
    required this.fadeContentEdge,
  });

  final bool fullNavigationSpace;
  final int initialIndex;
  final bool transparentNavigation;
  final bool floatingNavigation;
  final bool fadeContentEdge;

  @override
  State<_MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends State<_MainWrapper> {
  // Se crea cuando ya se conoce el rol (y por tanto el número de pestañas).
  PageController? _pageController;

  // Recordatorio de ejercicio: pestaña Actividades (-1 si el rol no la tiene) y
  // la ruta de esta pantalla, para cerrar lo que haya encima.
  int _activityTabIndex = -1;
  Route<dynamic>? _route;

  @override
  void initState() {
    super.initState();

    context.read<CheckRoleBLoc>().add(CheckRoleEvent());
    openActivityRequest.addListener(_openActivityFromNotification);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    openActivityRequest.removeListener(_openActivityFromNotification);
    _pageController?.dispose();
    super.dispose();
  }


  // ==========================================================
  // TOQUE EN EL RECORDATORIO DE EJERCICIO
  // ==========================================================

  void _openActivityFromNotification() {
    if (!mounted || !openActivityRequest.value) return;
    final controller = _pageController;
    // Todavía sin pestañas: se atiende al crearlas (_ensurePageController).
    if (controller == null || !controller.hasClients) return;

    openActivityRequest.value = false;
    final index = _activityTabIndex;
    if (index < 0) return;

    final route = _route;
    final exercising =
        context.read<ExerciseTrackingBloc>().state is ActiveExerciseState;
    if (!exercising && route != null && route.isActive) {
      Navigator.of(context).popUntil((r) => r == route || r.isFirst);
    }

    context.read<BottomBarBloc>().add(ChangeSelectedIndex(index));
    controller.jumpToPage(index);
  }


  // ==========================================================
  // PAGE CONTROLLER (índice inicial validado)
  // ==========================================================

  PageController _ensurePageController(int tabCount) {
    final existing = _pageController;

    if (existing != null) {
      return existing;
    }

    final maxIndex = tabCount > 0 ? tabCount - 1 : 0;
    var safeIndex = widget.initialIndex.clamp(0, maxIndex);

    // La app se abrió tocando el recordatorio: se empieza en Actividades.
    if (openActivityRequest.value) {
      if (_activityTabIndex >= 0) safeIndex = _activityTabIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        openActivityRequest.value = false;
      });
    }

    final controller = PageController(initialPage: safeIndex);
    _pageController = controller;

    // Si el índice pedido estaba fuera de rango, sincroniza el BLoC.
    if (context.read<BottomBarBloc>().state != safeIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<BottomBarBloc>().add(ChangeSelectedIndex(safeIndex));
        }
      });
    }

    return controller;
  }


  // ==========================================================
  // PAGE CHANGE (deslizar entre pantallas)
  // ==========================================================

  void onPageChange(int page) {
    context.read<BottomBarBloc>().add(
      ChangeSelectedIndex(page),
    );
  }


  // ==========================================================
  // TAB SELECTED (tocar la barra)
  // ==========================================================

  void _onTabSelected(int page) {
    context.read<BottomBarBloc>().add(
      ChangeSelectedIndex(page),
    );

    _pageController?.animateToPage(
      page,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOutCubic,
    );
  }


  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CheckRoleBLoc, AuthState>(
      builder: (context, state) {

        if (state is AuthInitial) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        debugPrint(
          'In screen ${state.toString()} '
          '[--------------------------DEBUG--------------------------]',
        );

        if (state is CheckAuthenticated) {
          final entries = tabsForRole(state.role);

          final tabs = entries.whereType<RoleTab>().toList();

          final isAdmin = state.role == UserRole.admin;

          _activityTabIndex = tabs.indexWhere(
            (tab) => tab.page is ExerciseTrackerMainPage,
          );

          final controller = _ensurePageController(tabs.length);

          // Pantalla de tracking bloqueada (ver TrackingLockScope): hay una
          // actividad y se está viendo esa pestaña.
          return TrackingLockScope(
            trackingTabIndex: tabs.indexWhere(
              (tab) => tab.page is ExerciseTrackerMainPage,
            ),
            builder: (context, locked) => PopScope(
              // Con la actividad en curso "atrás" no sale de la pantalla.
              canPop: !locked,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop && locked) {
                  CustomSnackBar.show(
                    context,
                    message: 'Guarda o descarta la actividad para salir.',
                  );
                }
              },
              // CAMBIO (encabezado con degradado): estilo de la barra de
              // estado según el tema, para que las pestañas sin AppBar no
              // hereden los iconos claros del encabezado de Inicio.
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: Theme.of(context).brightness == Brightness.dark
                    ? SystemUiOverlayStyle.light
                    : SystemUiOverlayStyle.dark,
                child: Scaffold(
                backgroundColor: context.colors.background,

                body: isAdmin
                    // Administrador: barra lateral (diseño original).
                    ? Row(
                        children: [
                          BlocBuilder<BottomBarBloc, int>(
                            builder: (context, selectedIndex) {
                              return MainSideNavBar(
                                entries: entries,
                                selectedIndex: selectedIndex,
                                onSelected: _onTabSelected,
                                fullSpace: widget.fullNavigationSpace,
                              );
                            },
                          ),

                          Expanded(
                            child: _mainWrapperBody(controller, tabs, locked),
                          ),
                        ],
                      )
                    // Miembro / Invitado, ESTÁTICA: la barra ocupa su espacio abajo.
                    : !widget.floatingNavigation
                    ? Column(
                        children: [
                          Expanded(
                            child: _fadeBottomEdge(
                              _mainWrapperBody(controller, tabs, locked),
                            ),
                          ),

                          // Bloqueada, la barra se oculta y la pantalla crece.
                          CollapsibleBar(
                            collapsed: locked,
                            child: BlocBuilder<BottomBarBloc, int>(
                              builder: (context, selectedIndex) {
                                return MainNavBar(
                                  entries: entries,
                                  selectedIndex: selectedIndex,
                                  onSelected: _onTabSelected,
                                  transparent: widget.transparentNavigation,
                                  fullSpace: widget.fullNavigationSpace,
                                  floating: false,
                                );
                              },
                            ),
                          ),
                        ],
                      )
                    // Miembro / Invitado, FLOTANTE: la barra va ENCIMA de las pantallas.
                    : Stack(
                        children: [
                          Positioned.fill(
                            child: _mainWrapperBodyWithBarInset(
                              context,
                              controller,
                              tabs,
                              locked,
                            ),
                          ),

                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: CollapsibleBar(
                              collapsed: locked,
                              child: BlocBuilder<BottomBarBloc, int>(
                                builder: (context, selectedIndex) {
                                  return MainNavBar(
                                    entries: entries,
                                    selectedIndex: selectedIndex,
                                    onSelected: _onTabSelected,
                                    transparent: widget.transparentNavigation,
                                    fullSpace: widget.fullNavigationSpace,
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
              ),
            ),
          );
        }

        if (state is Unauthenticated) {
          return const Scaffold(
            body: Center(
              child: Text('Could not load your account.'),
            ),
          );
        }

        return const Scaffold(
          body: Center(
            child: Text('An error happened, sorry.'),
          ),
        );
      },
    );
  }


  // ==========================================================
  // PAGE VIEW
  // ==========================================================

  Widget _mainWrapperBody(
    PageController controller,
    List<RoleTab> tabs,
    bool locked,
  ) {
    final trackingTabIndex = tabs.indexWhere(
      (tab) => tab.page is ExerciseTrackerMainPage,
    );

    // CAMBIO (mapas 3D): la pantalla de tracking avisa si muestra un mapa 3D;
    // mientras esa pestaña esté a la vista no se desliza entre pestañas.
    return TrackingMapSwipeGuard(
      trackingTabIndex: trackingTabIndex,
      builder: (context, mapCapturesSwipes) => PageView(
        controller: controller,
        onPageChanged: onPageChange,
        // Bloqueada la pantalla de tracking, o con un mapa 3D a la vista, no se
        // puede deslizar a otra pestaña.
        physics: locked || mapCapturesSwipes
            ? const NeverScrollableScrollPhysics()
            : null,
        children: tabs.map((tab) => tab.page).toList(),
      ),
    );
  }


  // ==========================================================
  // DESVANECIDO DEL BORDE INFERIOR (modo estático)
  // ==========================================================

  /// Desvanece los últimos píxeles del contenido hacia transparente para que
  /// se funda con el fondo en lugar de cortarse de golpe sobre la barra.
  Widget _fadeBottomEdge(Widget child) {
    if (!widget.fadeContentEdge) {
      return child;
    }

    const double fadeHeight = 28;

    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) {
        final start = rect.height <= fadeHeight
            ? 0.0
            : 1 - (fadeHeight / rect.height);

        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Colors.white, Colors.white, Colors.transparent],
          stops: [0.0, start, 1.0],
        ).createShader(rect);
      },
      child: child,
    );
  }


  // ==========================================================
  // PAGE VIEW + ESPACIO QUE TAPA LA BARRA FLOTANTE
  // ==========================================================

  /// Las páginas ocupan toda la pantalla (la barra va encima). Se les indica
  /// con MediaQuery cuánto tapa la barra abajo, para que ListView, SafeArea,
  /// etc. dejen ese espacio libre al final del contenido.
  Widget _mainWrapperBodyWithBarInset(
    BuildContext context,
    PageController controller,
    List<RoleTab> tabs,
    bool locked,
  ) {
    // Bloqueada la pantalla de tracking la barra se oculta: no hay espacio
    // que reservar y las páginas conservan el área segura real.
    if (locked) return _mainWrapperBody(controller, tabs, locked);

    final mediaQuery = MediaQuery.of(context);

    final barInset = MainNavBar.occupiedHeightOf(
      context,
      fullSpace: widget.fullNavigationSpace,
    );

    return MediaQuery(
      data: mediaQuery.copyWith(
        padding: mediaQuery.padding.copyWith(bottom: barInset),
        viewPadding: mediaQuery.viewPadding.copyWith(bottom: barInset),
      ),
      child: _mainWrapperBody(controller, tabs, locked),
    );
  }
}


// ============================================================
// TABS BY ROLE
// ============================================================

List<NavigationEntry> tabsForRole(UserRole role) {
  switch (role) {

    // --------------------------------------------------------
    // MEMBER
    // --------------------------------------------------------

    case UserRole.member:
      return [
        RoleTab(
          page: const MemberHomePage(),
          defaultIcon: Icons.home_outlined,
          filledIcon: Icons.home,
          label: 'Inicio',
          placement: NavItemPlacement.start,
        ),

        RoleTab(
          page: const ExerciseTrackerMainPage(),
          defaultIcon: Icons.play_arrow_outlined,
          filledIcon: Icons.play_arrow,
          label: 'Actividad',
          placement: NavItemPlacement.center,
        ),

        RoleTab(
          page: const MainProgressPage(),
          defaultIcon: Icons.bar_chart_outlined,
          filledIcon: Icons.bar_chart,
          label: 'Progreso',
          placement: NavItemPlacement.end,
        ),

        // UC-401: cuarta pestaña, solo para miembros.
        RoleTab(
          page: const MemberGroupPage(),
          defaultIcon: Icons.groups_outlined,
          filledIcon: Icons.groups,
          label: 'Grupos',
          placement: NavItemPlacement.end,
        ),
      ];


    // --------------------------------------------------------
    // ADMIN
    // --------------------------------------------------------

    case UserRole.admin:
      return [
        NavBarWidget(
          placement: NavItemPlacement.start,
          alignment: NavWidgetAlignment.center,
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          child: Image.asset(
            'assets/logos/logoV2.png',
            height: 55,
            fit: BoxFit.contain,
          ),
        ),

        // RoleTab(
        //   page: const AdminHomePage(),
        //   defaultIcon: Icons.home_outlined,
        //   filledIcon: Icons.home_filled,
        //   label: 'Inicio',
        //   placement: NavItemPlacement.start,
        // ),

        RoleTab(
          page: const MainAnthroAdminPage(),
          defaultIcon: Icons.analytics_outlined,
          filledIcon: Icons.analytics_rounded,
          label: 'Antropométricos',
          placement: NavItemPlacement.center,
        ),

        // NavBarWidget(
        //   placement: NavItemPlacement.center,
        //   padding: const EdgeInsets.symmetric(
        //     horizontal: 12,
        //     vertical: 8,
        //   ),
        //   child: Builder(
        //     builder: (context) => Divider(
        //       color: context.colors.onPrimary.withOpacity(0.15),
        //       thickness: 1,
        //     ),
        //   ),
        // ),

        RoleTab(
          page: const ProfileMainPage(),
          defaultIcon: Icons.person_outline,
          filledIcon: Icons.person_rounded,
          label: 'Perfil',
          placement: NavItemPlacement.end,
          // image: Image.asset(
          //   'assets/images/profile.png',
          //   fit: BoxFit.cover,
          // ),
        ),

        // NavBarWidget(
        //   placement: NavItemPlacement.end,
        //   alignment: NavWidgetAlignment.center,
        //   child: const Text(
        //     'Salud ULV',
        //     style: TextStyle(
        //       color: Colors.white54,
        //       fontSize: 12,
        //     ),
        //   ),
        // ),
      ];


    // --------------------------------------------------------
    // GUEST
    // --------------------------------------------------------

    case UserRole.guest:
      return [
        RoleTab(
          page: const MemberHomePage(),
          defaultIcon: Icons.home_outlined,
          filledIcon: Icons.home,
          label: 'Inicio',
          placement: NavItemPlacement.start,
        ),

        RoleTab(
          page: const ExerciseTrackerMainPage(),
          defaultIcon: Icons.play_arrow_outlined,
          filledIcon: Icons.play_arrow,
          label: 'Actividades',
          placement: NavItemPlacement.start,
        ),

        RoleTab(
          page: const MainProgressPage(),
          defaultIcon: Icons.bar_chart_outlined,
          filledIcon: Icons.bar_chart,
          label: 'Progreso',
          placement: NavItemPlacement.start,
        ),
      ];
  }
}
