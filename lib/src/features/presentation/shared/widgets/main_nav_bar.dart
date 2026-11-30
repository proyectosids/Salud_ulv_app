// ============================================================
// MAIN NAV BAR (SOLO UI)
// ============================================================
//
// CAMBIOS (separación de lógica y widget):
// - ARCHIVO NUEVO. Aquí vive todo lo visual de la navegación que antes
//   estaba dentro de `screens/main_wrapper.dart`: modelos de entradas
//   (NavigationEntry, RoleTab, NavBarWidget, enums), la barra inferior
//   [MainNavBar] y la barra lateral [MainSideNavBar].
// - Estos widgets NO usan BLoC ni PageController: reciben el índice
//   seleccionado y un callback [onSelected]. La lógica sigue en
//   `main_wrapper.dart`.
// - [MainNavBar] (Miembro/Invitado) se rediseñó: flota sobre las pantallas,
//   con iconos sobre el texto, cápsula suave en la opción activa y opción de
//   fondo transparente tipo cristal ([transparent]).
// - COLORES CENTRALIZADOS dentro de [MainNavBar.build]: las variables
//   `navColor` (fondo de la barra), `selectedColor` y `unselectedColor` se
//   cambian en ese único lugar y todas las pestañas los usan; ya no hay que
//   cambiar el color elemento por elemento. NO son parámetros del widget ni
//   de MainWrapper.
// - [MainNavBar] reparte sus celdas por igual (todas del mismo ancho, la
//   cápsula activa llena su celda) y soporta más páginas a futuro.
// - [MainNavBar.floating]: en modo estático (false) se quita el margen
//   superior para que no quede una franja vacía sobre la barra.
// - [MainSideNavBar] (Administrador) conserva su diseño original; solo se
//   movió de archivo y deja de leer el BLoC.

import 'dart:ui';

import 'package:flutter/material.dart';

import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';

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
// HELPERS (PUROS)
// ============================================================

NavItemPlacement _placementOf(NavigationEntry entry) {
  if (entry is RoleTab) {
    return entry.placement;
  }

  if (entry is NavBarWidget) {
    return entry.placement;
  }

  return NavItemPlacement.center;
}

/// Índice de página (solo cuentan los [RoleTab]) de la entrada [entryIndex].
int _pageIndexOf(List<NavigationEntry> entries, int entryIndex) {
  int pageIndex = 0;

  for (int i = 0; i < entryIndex; i++) {
    if (entries[i] is RoleTab) {
      pageIndex++;
    }
  }

  return pageIndex;
}

// ============================================================
// NAVIGATION WIDGET - INDEPENDENT WIDGET
// ============================================================

Widget _buildNavBarWidget(NavBarWidget item) {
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

// ============================================================
// NAVIGATION ITEM - PAGE TAB
// ============================================================

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.page,
    required this.isSelected,
    required this.onTap,
    required this.vertical,
    this.selectedColor,
    this.unselectedColor,
  });

  final RoleTab tab;
  final int page;
  final bool isSelected;
  final VoidCallback onTap;
  final bool vertical;

  /// Colores de la pestaña seleccionada / no seleccionada. Si son null se
  /// usan textPrimary / textSecondary del tema.
  final Color? selectedColor;
  final Color? unselectedColor;

  @override
  Widget build(BuildContext context) {
    final selectedForeground = selectedColor ?? context.colors.textPrimary;
    final unselectedForeground =
        unselectedColor ?? context.colors.textSecondary;

    final foreground = isSelected
        ? selectedForeground
        : unselectedForeground;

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

      // Seleccionado: icono relleno ("bold") y color resaltado.
      return Icon(
        isSelected ? tab.filledIcon : tab.defaultIcon,
        color: foreground,
        size: 24,
      );
    }

    final animatedIcon = AnimatedSwitcher(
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
          '${page}_${tab.image != null}_$isSelected',
        ),
        child: buildIcon(),
      ),
    );

    final labelStyle = TextStyle(
      color: foreground,
      fontSize: context.fontsSize.caption,
      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
    );

    // ----------------------------------------------------------
    // VERTICAL (Administrador): diseño original, sin cambios.
    // ----------------------------------------------------------
    if (vertical) {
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
            margin: const EdgeInsets.symmetric(
              horizontal: 5,
              vertical: 3,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: isSelected
                  ? context.colors.primary
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(17),
              boxShadow: isSelected ? context.shadows.sm() : null,
            ),
            child: Row(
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

                animatedIcon,

                const SizedBox(width: 11),

                Expanded(
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOut,
                    style: labelStyle,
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
            ),
          ),
        ),
      );
    }

    // ----------------------------------------------------------
    // HORIZONTAL (Miembro): icono sobre el texto + cápsula suave
    // detrás de la opción activa.
    // ----------------------------------------------------------
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOutCubic,
          // CAMBIO: width infinito = la cápsula llena toda la celda, así todas
          // las opciones miden lo mismo (antes se ajustaba al texto).
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            // CAMBIO (paletas de color): la cápsula toma el primary de la
            // paleta (antes un gris suave). Sin seleccionar es el mismo color
            // transparente, para que la animación no pase por gris.
            color: isSelected
                ? context.colors.primary
                : context.colors.primary.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              animatedIcon,

              const SizedBox(height: 4),

              // FittedBox evita overflow en pantallas angostas.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOut,
                    style: labelStyle,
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
}

// ============================================================
// BUILD ENTRY (ITEM O WIDGET INDEPENDIENTE)
// ============================================================

Widget _buildEntry({
  required List<NavigationEntry> entries,
  required int entryIndex,
  required int selectedIndex,
  required ValueChanged<int> onSelected,
  required bool vertical,
  Color? selectedColor,
  Color? unselectedColor,
}) {
  final entry = entries[entryIndex];

  if (entry is RoleTab) {
    final page = _pageIndexOf(entries, entryIndex);

    return _NavItem(
      tab: entry,
      page: page,
      isSelected: selectedIndex == page,
      onTap: () => onSelected(page),
      vertical: vertical,
      selectedColor: selectedColor,
      unselectedColor: unselectedColor,
    );
  }

  if (entry is NavBarWidget) {
    return _buildNavBarWidget(entry);
  }

  return const SizedBox.shrink();
}

// ============================================================
// MAIN NAV BAR - HORIZONTAL (MIEMBRO / INVITADO)
// ============================================================

/// Barra de navegación inferior flotante.
///
/// Se coloca dentro de un [Stack] ENCIMA de las pantallas (con
/// [Positioned] abajo); no reserva espacio. Para que el contenido no quede
/// tapado, quien la use puede reservar [occupiedHeightOf] como padding
/// inferior de las páginas.
class MainNavBar extends StatelessWidget {
  const MainNavBar({
    super.key,
    required this.entries,
    required this.selectedIndex,
    required this.onSelected,
    this.transparent = false,
    this.glassOpacity = 0.55,
    this.blurSigma = 18,
    this.fullSpace = false,
    this.floating = true,
  });

  /// Entradas de navegación (pestañas y widgets independientes).
  final List<NavigationEntry> entries;

  /// Índice de la página seleccionada (solo cuentan los [RoleTab]).
  final int selectedIndex;

  /// Se llama con el índice de página al tocar una pestaña.
  final ValueChanged<int> onSelected;

  /// true: fondo semitransparente con desenfoque (cristal).
  /// false: fondo sólido (color tertiary del tema).
  final bool transparent;

  /// Opacidad del color de fondo en modo [transparent] (0 a 1).
  final double glassOpacity;

  /// Intensidad del desenfoque en modo [transparent].
  final double blurSigma;

  /// true: la barra ocupa todo el ancho, sin márgenes ni esquinas.
  final bool fullSpace;

  /// true (flotante): margen superior de 5 px. false (estática): sin margen
  /// superior, para que no quede una franja vacía entre el contenido y la
  /// barra.
  final bool floating;

  static const double barHeight = 76;
  static const EdgeInsets _floatingMargin = EdgeInsets.fromLTRB(12, 5, 12, 10);
  static const EdgeInsets _staticMargin = EdgeInsets.fromLTRB(12, 0, 12, 10);

  /// Alto total que la barra ocupa sobre las pantallas, incluyendo márgenes
  /// y el área segura inferior del dispositivo.
  static double occupiedHeightOf(
    BuildContext context, {
    bool fullSpace = false,
  }) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final margin = fullSpace ? EdgeInsets.zero : _floatingMargin;

    return barHeight +
        margin.top +
        (safeBottom > margin.bottom ? safeBottom : margin.bottom);
  }

  // ----------------------------------------------------------
  // CELDAS IGUALES
  // ----------------------------------------------------------
  // CAMBIO: antes se armaban 3 grupos (start/center/end) con flex por
  // cantidad. Ahora es UNA fila donde cada entrada es un Expanded del mismo
  // peso: el ancho se reparte por igual sin importar cuántas páginas haya.
  // [placement] solo define el orden (start, center, end).
  List<Widget> _cells({
    required Color selectedColor,
    required Color unselectedColor,
  }) {
    final cells = <Widget>[];

    for (final placement in NavItemPlacement.values) {
      for (int i = 0; i < entries.length; i++) {
        if (_placementOf(entries[i]) != placement) {
          continue;
        }

        cells.add(
          Expanded(
            child: _buildEntry(
              entries: entries,
              entryIndex: i,
              selectedIndex: selectedIndex,
              onSelected: onSelected,
              vertical: false,
              selectedColor: selectedColor,
              unselectedColor: unselectedColor,
            ),
          ),
        );
      }
    }

    return cells;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(fullSpace ? 0 : 25);

    // ------------------------------------------------------------
    // COLORES DE LA BARRA: se cambian AQUÍ, una sola vez.
    // ------------------------------------------------------------
    final Color navColor = colors.surface; // fondo de la barra
    // CAMBIO (paletas de color): icono y texto sobre la cápsula primary. En
    // claro, el tono profundo de la paleta; en oscuro, el texto principal.
    final Color selectedColor = Theme.of(context).brightness == Brightness.dark
        ? colors.textPrimary
        : colors.onSecondary; // pestaña seleccionada
    final Color unselectedColor = colors.textSecondary; // no seleccionadas

    Widget bar = Container(
      width: double.infinity,
      height: barHeight,
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: transparent
            ? navColor.withValues(alpha: glassOpacity)
            : navColor,
        borderRadius: radius,
        border: transparent
            ? Border.all(color: Colors.white.withValues(alpha: 0.18))
            : null,
        // Con cristal no hay sombra: el desenfoque ya separa la barra.
        boxShadow: (fullSpace || transparent) ? null : context.shadows.xl(),
      ),
      child: Row(
        children: _cells(
          selectedColor: selectedColor,
          unselectedColor: unselectedColor,
        ),
      ),
    );

    // Cristal: desenfoca lo que pasa por detrás de la barra.
    if (transparent) {
      bar = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: bar,
        ),
      );
    }

    return SafeArea(
      top: false,
      bottom: true,
      minimum: fullSpace
          ? EdgeInsets.zero
          : (floating ? _floatingMargin : _staticMargin),
      child: bar,
    );
  }
}

// ============================================================
// MAIN SIDE NAV BAR - VERTICAL (ADMINISTRADOR)
// ============================================================

/// Barra lateral del administrador. Diseño original, solo movida de archivo.
class MainSideNavBar extends StatelessWidget {
  const MainSideNavBar({
    super.key,
    required this.entries,
    required this.selectedIndex,
    required this.onSelected,
    this.fullSpace = false,
    this.header,
    this.footer,
  });

  final List<NavigationEntry> entries;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// true: sin márgenes ni esquinas redondeadas.
  final bool fullSpace;

  final Widget? header;
  final Widget? footer;

  List<Widget> _group(NavItemPlacement placement, Color unselectedColor) {
    final items = <Widget>[];

    for (int i = 0; i < entries.length; i++) {
      if (_placementOf(entries[i]) != placement) {
        continue;
      }

      items.add(
        _buildEntry(
          entries: entries,
          entryIndex: i,
          selectedIndex: selectedIndex,
          onSelected: onSelected,
          vertical: true,
          unselectedColor: unselectedColor,
        ),
      );
    }

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final full = fullSpace;

    // CAMBIO (paletas de color): las pestañas sin seleccionar van sobre
    // tertiary, que es claro u oscuro según la paleta.
    final unselected = context.colors.readableOn(
      context.colors.tertiary,
      preferred: context.colors.textSecondary,
    );

    final startItems = _group(NavItemPlacement.start, unselected);
    final centerItems = _group(NavItemPlacement.center, unselected);
    final endItems = _group(NavItemPlacement.end, unselected);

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
          borderRadius: BorderRadius.circular(full ? 0 : 25),
          boxShadow: full ? null : context.shadows.xl(),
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
                color: context.colors.onPrimary.withValues(alpha: 0.12),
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
                    ...startItems,

                    if (centerItems.isNotEmpty) const SizedBox(height: 12),

                    ...centerItems,

                    if (endItems.isNotEmpty) const SizedBox(height: 12),

                    ...endItems,
                  ],
                ),
              ),
            ),

            // FOOTER
            if (footer != null) ...[
              const SizedBox(height: 10),

              Divider(
                color: context.colors.onPrimary.withValues(alpha: 0.12),
                indent: 10,
                endIndent: 10,
              ),

              const SizedBox(height: 10),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: footer,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
