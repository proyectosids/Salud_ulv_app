
import 'package:flutter/material.dart';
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

import 'package:salud_ulv_app/src/features/presentation/screens/admin/anthropometrics/main_screen.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/admin/home_admin.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/exercise tracking/exercise_tracking_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/home_member.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/profile_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/main_records_page.dart';

import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';


// ============================================================
// NAVIGATION CONFIGURATION
// ============================================================

enum NavItemPlacement {
  start,
  center,
  end,
}

enum NavWidgetAlignment {
  start,
  center,
  end,
}


// ============================================================
// NAVIGATION ENTRY
// ============================================================

abstract class NavigationEntry {
  const NavigationEntry();
}


// ============================================================
// MAIN WRAPPER
// ============================================================

class MainWrapper extends StatelessWidget {
  const MainWrapper({
    super.key,
    this.fullNavigationSpace = false,
  });

  /// true: el navegador ocupa todo su espacio disponible.
  ///
  /// false: el navegador conserva márgenes y esquinas redondeadas.
  final bool fullNavigationSpace;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => BottomBarBloc(initialIndex: 1),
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
      child: _MainWrapper(
        fullNavigationSpace: fullNavigationSpace,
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
  });

  final bool fullNavigationSpace;

  @override
  State<_MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends State<_MainWrapper> {
  late PageController pageController;

  static const int _initialIndex = 0;

  @override
  void initState() {
    super.initState();

    context.read<CheckRoleBLoc>().add(CheckRoleEvent());

    pageController = PageController(
      initialPage: _initialIndex,
    );

    context.read<BottomBarBloc>().add(
      ChangeSelectedIndex(_initialIndex),
    );
  }

  @override
  void dispose() {
    pageController.dispose();
    super.dispose();
  }


  // ==========================================================
  // PAGE CHANGE
  // ==========================================================

  void onPageChange(int page) {
    context.read<BottomBarBloc>().add(
      ChangeSelectedIndex(page),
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
          final showFab = state.role == UserRole.member;

          return Scaffold(
            backgroundColor: context.colors.background,

            body: isAdmin
                ? Row(
                    children: [
                      _mainWrapperSideNavBar(
                        context,
                        entries,
                        showFab,
                        header: null,
                        footer: null,
                      ),

                      Expanded(
                        child: _mainWrapperBody(tabs),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      Expanded(
                        child: _mainWrapperBody(tabs),
                      ),

                      _mainWrapperBottomNavBar(
                        context,
                        entries,
                        showFab,
                      ),
                    ],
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

  Widget _mainWrapperBody(List<RoleTab> tabs) {
    return PageView(
      controller: pageController,
      onPageChanged: onPageChange,
      children: tabs.map((tab) => tab.page).toList(),
    );
  }


  // ==========================================================
  // PAGE INDEX
  // ==========================================================

  int _getPageIndex(
    List<NavigationEntry> entries,
    int entryIndex,
  ) {
    int pageIndex = 0;

    for (int i = 0; i < entryIndex; i++) {
      if (entries[i] is RoleTab) {
        pageIndex++;
      }
    }

    return pageIndex;
  }


  // ==========================================================
  // GET ENTRY PLACEMENT
  // ==========================================================

  NavItemPlacement _getPlacement(NavigationEntry entry) {
    if (entry is RoleTab) {
      return entry.placement;
    }

    if (entry is NavBarWidget) {
      return entry.placement;
    }

    return NavItemPlacement.center;
  }


  // ==========================================================
  // NAVIGATION ENTRY BUILDER
  // ==========================================================

  Widget _buildNavigationEntry(
    BuildContext context, {
    required NavigationEntry entry,
    required int page,
    required bool vertical,
  }) {
    if (entry is RoleTab) {
      return _navigationItem(
        context,
        tab: entry,
        page: page,
        vertical: vertical,
      );
    }

    if (entry is NavBarWidget) {
      return _navigationWidget(
        entry,
        vertical: vertical,
      );
    }

    return const SizedBox.shrink();
  }


  // ==========================================================
  // NAVIGATION ITEM - PAGE TAB
  // ==========================================================

  Widget _navigationItem(
    BuildContext context, {
    required RoleTab tab,
    required int page,
    required bool vertical,
  }) {
    final isSelected =
        context.watch<BottomBarBloc>().state == page;

    final selectedBackground = context.colors.tertiary;
    final selectedForeground = context.colors.primary;
    final unselectedForeground = context.colors.onPrimary;

    final foreground = isSelected
        ? selectedForeground
        : unselectedForeground;

    void onTap() {
      context.read<BottomBarBloc>().add(
        ChangeSelectedIndex(page),
      );

      pageController.animateToPage(
        page,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOutCubic,
      );
    }

    Widget buildIcon() {
      if (tab.image != null) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: SizedBox(
            width: vertical ? 27 : 26,
            height: vertical ? 27 : 26,
            child: tab.image!,
          ),
        );
      }

      return Icon(
        isSelected ? tab.filledIcon : tab.defaultIcon,
        color: foreground,
        size: 24,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedScale(
        scale: isSelected ? 1 : 0.96,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOutCubic,

          margin: vertical
              ? const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 3,
                )
              : const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 5,
                ),

          padding: vertical
              ? const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                )
              : const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 7,
                ),

          decoration: BoxDecoration(
            color: isSelected
                ? selectedBackground
                : Colors.transparent,
            borderRadius: BorderRadius.circular(17),
            boxShadow: isSelected
                ? context.shadows.sm()
                : null,
          ),

          child: vertical
              ? Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOutCubic,
                      width: 3,
                      height: isSelected ? 27 : 0,
                      decoration: BoxDecoration(
                        color: selectedForeground,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),

                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: isSelected ? 8 : 10,
                    ),

                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      transitionBuilder: (child, animation) {
                        return ScaleTransition(
                          scale: animation,
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        );
                      },
                      child: KeyedSubtree(
                        key: ValueKey(
                          '${page}_${tab.image != null}_${isSelected}',
                        ),
                        child: buildIcon(),
                      ),
                    ),

                    const SizedBox(width: 11),

                    Expanded(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeInOut,
                        style: TextStyle(
                          color: foreground,
                          fontSize: context.fontsSize.caption,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                        child: Text(
                          tab.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),

                    AnimatedOpacity(
                      opacity: isSelected ? 1 : 0,
                      duration: const Duration(milliseconds: 250),
                      child: Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 12,
                        color: selectedForeground,
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      transitionBuilder: (child, animation) {
                        return ScaleTransition(
                          scale: animation,
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        );
                      },
                      child: KeyedSubtree(
                        key: ValueKey(
                          '${page}_${tab.image != null}_${isSelected}',
                        ),
                        child: buildIcon(),
                      ),
                    ),

                    const SizedBox(height: 4),

                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeInOut,
                          style: TextStyle(
                            color: foreground,
                            fontSize: context.fontsSize.caption,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                          child: Text(
                            tab.label,
                            maxLines: 1,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }


  // ==========================================================
  // NAVIGATION WIDGET - INDEPENDENT WIDGET
  // ==========================================================

  Widget _navigationWidget(
    NavBarWidget item, {
    required bool vertical,
  }) {
    final alignment = switch (item.alignment) {
      NavWidgetAlignment.start => Alignment.centerLeft,
      NavWidgetAlignment.center => Alignment.center,
      NavWidgetAlignment.end => Alignment.centerRight,
    };

    Widget child = Padding(
      padding: item.padding,
      child: Align(
        alignment: alignment,
        child: item.child,
      ),
    );

    if (item.width != null) {
      child = SizedBox(
        width: item.width,
        child: child,
      );
    }

    if (item.onTap != null) {
      child = Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: item.onTap,
          child: child,
        ),
      );
    }

    return child;
  }


  // ==========================================================
  // HORIZONTAL NAVIGATION GROUP
  // ==========================================================

  Widget _horizontalNavigationGroup(
    BuildContext context,
    List<NavigationEntry> entries,
    NavItemPlacement placement,
  ) {
    final indexes = <int>[];

    for (int i = 0; i < entries.length; i++) {
      if (_getPlacement(entries[i]) == placement) {
        indexes.add(i);
      }
    }

    if (indexes.isEmpty) {
      return const SizedBox.shrink();
    }

    return Expanded(
      flex: indexes.length,
      child: Row(
        children: [
          for (final index in indexes)
            Expanded(
              child: _buildNavigationEntry(
                context,
                entry: entries[index],
                page: entries[index] is RoleTab
                    ? _getPageIndex(entries, index)
                    : -1,
                vertical: false,
              ),
            ),
        ],
      ),
    );
  }


  // ==========================================================
  // HORIZONTAL NAVIGATION - MEMBER / GUEST
  // ==========================================================

  Widget _mainWrapperBottomNavBar(
    BuildContext context,
    List<NavigationEntry> entries,
    bool showFab,
  ) {
    final full = widget.fullNavigationSpace;

    return SafeArea(
      top: false,
      bottom: true,

      // En modo completo no hay márgenes exteriores.
      minimum: full
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(12, 5, 12, 10),

      child: Container(
        width: double.infinity,
        height: 76,

        decoration: BoxDecoration(
          color: context.colors.tertiary,

          // Sin esquinas cuando ocupa todo el espacio.
          borderRadius: BorderRadius.circular(
            full ? 0 : 25,
          ),

          boxShadow: full
              ? null
              : context.shadows.xl(),
        ),

        padding: const EdgeInsets.symmetric(
          horizontal: 7,
          vertical: 3,
        ),

        child: Row(
          children: [
            _horizontalNavigationGroup(
              context,
              entries,
              NavItemPlacement.start,
            ),

            _horizontalNavigationGroup(
              context,
              entries,
              NavItemPlacement.center,
            ),

            _horizontalNavigationGroup(
              context,
              entries,
              NavItemPlacement.end,
            ),
          ],
        ),
      ),
    );
  }


  // ==========================================================
  // VERTICAL NAVIGATION GROUP
  // ==========================================================

  List<Widget> _verticalNavigationGroup(
    BuildContext context,
    List<NavigationEntry> entries,
    NavItemPlacement placement,
  ) {
    final items = <Widget>[];

    for (int i = 0; i < entries.length; i++) {
      final entry = entries[i];

      if (_getPlacement(entry) != placement) {
        continue;
      }

      items.add(
        _buildNavigationEntry(
          context,
          entry: entry,
          page: _getPageIndex(entries, i),
          vertical: true,
        ),
      );
    }

    return items;
  }


  // ==========================================================
  // VERTICAL NAVIGATION - ADMIN
  // ==========================================================

  Widget _mainWrapperSideNavBar(
    BuildContext context,
    List<NavigationEntry> entries,
    bool showFab, {
    Widget? header,
    Widget? footer,
  }) {
    final full = widget.fullNavigationSpace;

    return SafeArea(
      top: true,
      bottom: true,

      child: Container(
        width: 225,

        // En modo completo desaparecen los márgenes.
        margin: full
            ? EdgeInsets.zero
            : const EdgeInsets.fromLTRB(12, 12, 8, 12),

        padding: const EdgeInsets.symmetric(
          horizontal: 7,
          vertical: 15,
        ),

        decoration: BoxDecoration(
          color: context.colors.tertiary,

          borderRadius: BorderRadius.circular(
            full ? 0 : 25,
          ),

          boxShadow: full
              ? null
              : context.shadows.xl(),
        ),

        child: Column(
          children: [
            // HEADER
            if (header != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: header,
              ),

              const SizedBox(height: 10),

              Divider(
                color: context.colors.onPrimary.withOpacity(0.12),
                indent: 10,
                endIndent: 10,
              ),

              const SizedBox(height: 8),
            ],

            // NAVIGATION ITEMS
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // START
                    ..._verticalNavigationGroup(
                      context,
                      entries,
                      NavItemPlacement.start,
                    ),

                    if (_verticalNavigationGroup(
                      context,
                      entries,
                      NavItemPlacement.center,
                    ).isNotEmpty)
                      const SizedBox(height: 12),

                    // CENTER
                    ..._verticalNavigationGroup(
                      context,
                      entries,
                      NavItemPlacement.center,
                    ),

                    if (_verticalNavigationGroup(
                      context,
                      entries,
                      NavItemPlacement.end,
                    ).isNotEmpty)
                      const SizedBox(height: 12),

                    // END
                    ..._verticalNavigationGroup(
                      context,
                      entries,
                      NavItemPlacement.end,
                    ),
                  ],
                ),
              ),
            ),

            // FOOTER
            if (footer != null) ...[
              const SizedBox(height: 10),

              Divider(
                color: context.colors.onPrimary.withOpacity(0.12),
                indent: 10,
                endIndent: 10,
              ),

              const SizedBox(height: 10),

              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                ),
                child: footer,
              ),
            ],
          ],
        ),
      ),
    );
  }
}


// ============================================================
// ROLE TAB
// ============================================================

class RoleTab extends NavigationEntry {
  const RoleTab({
    required this.page,
    required this.defaultIcon,
    required this.filledIcon,
    required this.label,
    this.image,
    this.placement = NavItemPlacement.center,
  });

  final Widget page;

  final IconData defaultIcon;
  final IconData filledIcon;

  final String label;

  final Widget? image;

  final NavItemPlacement placement;
}


// ============================================================
// NAV BAR WIDGET
// ============================================================

class NavBarWidget extends NavigationEntry {
  const NavBarWidget({
    required this.child,
    this.placement = NavItemPlacement.start,
    this.alignment = NavWidgetAlignment.center,
    this.padding = const EdgeInsets.symmetric(
      horizontal: 10,
      vertical: 8,
    ),
    this.width,
    this.onTap,
  });

  final Widget child;

  final NavItemPlacement placement;

  final NavWidgetAlignment alignment;

  final EdgeInsetsGeometry padding;

  final double? width;

  final VoidCallback? onTap;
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
          label: 'Actividades',
          placement: NavItemPlacement.center,
        ),

        RoleTab(
          page: const MainProgressPage(),
          defaultIcon: Icons.bar_chart_outlined,
          filledIcon: Icons.bar_chart,
          label: 'Progreso',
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
