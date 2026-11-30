// AVISOS (SNACK BAR)
//
// CAMBIOS (rediseño "píldora"):
// - DISEÑO: el aviso pasa de una barra de color a una píldora flotante y
//   centrada que ocupa solo lo que necesita el mensaje: fondo y borde teñidos
//   según el tipo, texto en el color principal del tema, icono dentro de un
//   círculo sólido y botón sólido. Con mensajes largos crece en varias líneas.
// - TIPOS: nuevo [CustomSnackBarType] (success, error, info). El icono distingue
//   el tipo, no solo el color.
// - [CustomSnackBar.show]: el parámetro `backgroundColor` se reemplazó por
//   `type` (por defecto info). Un aviso sin tipo antes usaba `secondary`.
// - NUEVO [CustomSnackBar.showInfo].
// - [CustomSnackBar.showError] ahora admite `action` y `replaceCurrent`.
// - Se mantiene: duración, `replaceCurrent`, deslizar para cerrar y que un
//   aviso con botón permanezca hasta tocarlo.

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';

enum CustomSnackBarType { success, error, info }

class CustomSnackBar {
  CustomSnackBar._();

  static void show(
    BuildContext context, {
    required String message,
    CustomSnackBarType type = CustomSnackBarType.info,
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
    // CAMBIO: false = esperar a que termine el aviso que se está mostrando.
    bool replaceCurrent = true,
    // false = un aviso con botón que de todos modos se cierra solo.
    bool? persist,
  }) {
    if (replaceCurrent) ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Center(
          heightFactor: 1,
          child: _SnackBarPill(message: message, type: type, action: action),
        ),
        // El SnackBar solo aporta posición y animación: lo visible es la
        // píldora. Sin recorte, para que no se corte su sombra.
        backgroundColor: Colors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        clipBehavior: Clip.none,
        duration: duration,
        behavior: .floating,
        // El botón va dentro de la píldora; así se conserva que un aviso con
        // botón no se cierre solo.
        persist: persist ?? action != null,
      ),
    );
  }

  static void showSuccess(
    BuildContext context,
    String message, {
    bool replaceCurrent = true,
  }) {
    show(
      context,
      message: message,
      type: CustomSnackBarType.success,
      replaceCurrent: replaceCurrent,
    );
  }

  static void showError(
    BuildContext context,
    String message, {
    SnackBarAction? action,
    bool replaceCurrent = true,
  }) {
    show(
      context,
      message: message,
      type: CustomSnackBarType.error,
      action: action,
      replaceCurrent: replaceCurrent,
    );
  }

  static void showInfo(
    BuildContext context,
    String message, {
    bool replaceCurrent = true,
  }) {
    show(context, message: message, replaceCurrent: replaceCurrent);
  }
}

/// Lo que se ve del aviso. Es un widget aparte para que siga el tema si cambia
/// mientras el aviso está en pantalla.
class _SnackBarPill extends StatelessWidget {
  const _SnackBarPill({
    required this.message,
    required this.type,
    required this.action,
  });

  final String message;
  final CustomSnackBarType type;
  final SnackBarAction? action;

  static const double _radius = 24;
  static const double _iconCircleSize = 36;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Tono oscurecido de un color del tema, para que el icono se lea encima.
    Color deepen(Color color) =>
        Color.alphaBlend(Colors.black.withValues(alpha: 0.2), color);

    // [base] tiñe el fondo y el borde; [fill] rellena el círculo y el botón.
    final (IconData icon, Color base, Color fill) = switch (type) {
      CustomSnackBarType.success => (
        Icons.check_rounded,
        colors.success,
        isDark ? colors.success : deepen(colors.success),
      ),
      CustomSnackBarType.error => (
        Icons.priority_high_rounded,
        colors.danger,
        isDark ? deepen(colors.danger) : colors.danger,
      ),
      CustomSnackBarType.info => (
        Icons.priority_high_rounded,
        colors.tertiary,
        colors.tertiary,
      ),
    };

    final onFill = colors.readableOn(
      fill,
      preferred: isDark ? colors.textPrimary : colors.textAlt,
      minContrast: 4.5,
    );

    // El azul de información es muy oscuro: en tema oscuro necesita más tinte.
    final strongTint = isDark && type == CustomSnackBarType.info;
    Color tint(double alpha) =>
        Color.alphaBlend(base.withValues(alpha: alpha), colors.surface);

    Widget iconWidget = Icon(icon, size: context.iconSize.md, color: onFill);
    // La "i" de información es el signo de exclamación girado.
    if (type == CustomSnackBarType.info) {
      iconWidget = RotatedBox(quarterTurns: 2, child: iconWidget);
    }

    final action = this.action;

    return Container(
      constraints: BoxConstraints(minHeight: spacing.xxl),
      padding: EdgeInsets.fromLTRB(
        spacing.xs,
        spacing.xs,
        action == null ? spacing.md : spacing.xs,
        spacing.xs,
      ),
      decoration: BoxDecoration(
        color: tint(strongTint ? 0.3 : 0.16),
        borderRadius: BorderRadius.circular(_radius),
        border: Border.all(color: tint(strongTint ? 0.6 : 0.45)),
        boxShadow: context.shadows.md(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: _iconCircleSize,
            height: _iconCircleSize,
            decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: iconWidget,
          ),
          SizedBox(width: spacing.sm + spacing.xs),
          Flexible(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.textPrimary,
                fontSize: context.fonts.caption,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
          if (action != null) ...[
            SizedBox(width: spacing.sm),
            SnackBarAction(
              label: action.label,
              onPressed: action.onPressed,
              backgroundColor: fill,
              textColor: onFill,
            ),
          ],
        ],
      ),
    );
  }
}
