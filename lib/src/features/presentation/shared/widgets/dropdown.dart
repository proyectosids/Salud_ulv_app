
import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

// ============================================================
// DROPDOWN OPTION
// ============================================================

class CustomDropdownOption<T> {
  const CustomDropdownOption({
    required this.label,
    required this.value,
    this.icon,
    this.onTap,
    this.enabled = true,
  });

  final String label;
  final T value;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool enabled;
}

// ============================================================
// CUSTOM DROPDOWN BUTTON
// ============================================================

class CustomDropdownButton<T> extends StatefulWidget {
  const CustomDropdownButton({
    super.key,
    required this.options,

    // --- Selección ---
    this.initialValue,
    this.hintText = 'Seleccionar opción',
    this.onSelected,

    // --- Tamaño ---
    this.pWidth,
    this.pHeight,
    this.expandHorizontal = false,

    // --- Estado ---
    this.enabled = true,

    // --- Apariencia ---
    this.backgroundColor,
    this.textColor,
    this.borderColor,
    this.iconColor,
    this.optionTextColor,
    this.selectedOptionColor,
    this.borderRadius,
    this.internalPadding,
    this.icon = Icons.keyboard_arrow_down_rounded,
    this.iconSize = 24,
    this.textSize,

    // --- Opciones ---
    this.showOptionIcons = true,
    this.showSelectedCheck = false,

    // --- Menú ---
    this.menuMaxHeight = 400,
    this.menuColor,
    this.menuElevation = 8,
  });

  final List<CustomDropdownOption<T>> options;

  // Selección
  final T? initialValue;
  final String hintText;
  final ValueChanged<T>? onSelected;

  // Tamaño
  final double? pWidth;
  final double? pHeight;
  final bool expandHorizontal;

  // Estado
  final bool enabled;

  // Apariencia
  final Color? backgroundColor;
  final Color? textColor;
  final Color? borderColor;
  final Color? iconColor;
  final Color? optionTextColor;
  final Color? selectedOptionColor;

  final double? borderRadius;
  final double? internalPadding;

  final IconData icon;
  final double iconSize;
  final double? textSize;

  // Opciones
  final bool showOptionIcons;
  final bool showSelectedCheck;

  // Menú
  final double menuMaxHeight;
  final Color? menuColor;
  final double menuElevation;

  @override
  State<CustomDropdownButton<T>> createState() =>
      _CustomDropdownButtonState<T>();
}

// ============================================================
// STATE
// ============================================================

class _CustomDropdownButtonState<T>
    extends State<CustomDropdownButton<T>> {

  T? _selectedValue;

  @override
  void initState() {
    super.initState();
    _selectedValue = widget.initialValue;
  }

  @override
  void didUpdateWidget(
    covariant CustomDropdownButton<T> oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.initialValue != widget.initialValue) {
      _selectedValue = widget.initialValue;
    }

    // Si la opción seleccionada ya no existe, limpiar selección.
    if (!widget.options.any(
      (option) => option.value == _selectedValue,
    )) {
      _selectedValue = widget.initialValue;
    }
  }

  // ----------------------------------------------------------
  // SELECTED OPTION
  // ----------------------------------------------------------

  CustomDropdownOption<T>? get _selectedOption {
    for (final option in widget.options) {
      if (option.value == _selectedValue) {
        return option;
      }
    }

    return null;
  }

  // ----------------------------------------------------------
  // SELECT OPTION
  // ----------------------------------------------------------

  void _selectOption(CustomDropdownOption<T> option) {
    if (!option.enabled) return;

    setState(() {
      _selectedValue = option.value;
    });

    option.onTap?.call();
    widget.onSelected?.call(option.value);
  }

  // ----------------------------------------------------------
  // BUILD
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    final selectedOption = _selectedOption;

    final backgroundColor =
        widget.backgroundColor ?? colors.surface;

    final textColor =
        widget.textColor ?? colors.textPrimary;

    final borderColor =
        widget.borderColor ?? colors.border;

    final iconColor =
        widget.iconColor ?? colors.onSecondary;

    final optionTextColor =
        widget.optionTextColor ?? colors.textPrimary;

    final selectedOptionColor =
        widget.selectedOptionColor ?? colors.onSecondary;

    final radius = BorderRadius.circular(
      widget.borderRadius ?? spacing.radiusMd,
    );

    // ========================================================
    // DROPDOWN MENU
    // ========================================================

    final dropdown = PopupMenuButton<CustomDropdownOption<T>>(
      enabled: widget.enabled && widget.options.isNotEmpty,

      tooltip: '',

      // No utilizar initialValue para controlar la selección.
      // La selección se maneja directamente en _selectOption.

      offset: const Offset(0, 8),

      color: widget.menuColor ?? colors.surface,

      elevation: widget.menuElevation,

      surfaceTintColor: Colors.transparent,

      shadowColor: Colors.black.withValues(alpha: 0.12),

      constraints: BoxConstraints(
        minWidth: widget.pWidth ?? 180,
        maxWidth: widget.pWidth ?? double.infinity,
        maxHeight: widget.menuMaxHeight,
      ),

      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: borderColor,
          width: 1,
        ),
      ),

      // ------------------------------------------------------
      // OPTIONS
      // ------------------------------------------------------

      itemBuilder: (context) {
        return widget.options.map((option) {

          final isSelected =
              option.value == _selectedValue;

          final optionColor = !option.enabled
              ? optionTextColor.withValues(alpha: 0.35)
              : isSelected
                  ? selectedOptionColor
                  : optionTextColor;

          return PopupMenuItem<CustomDropdownOption<T>>(
            value: option,
            enabled: option.enabled,

            // Altura uniforme para todas las opciones.
            height: 48,

            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
            ),

            child: Row(
              mainAxisSize: MainAxisSize.max,
              children: [

                // OPTION ICON
                if (widget.showOptionIcons &&
                    option.icon != null) ...[
                  Icon(
                    option.icon,
                    size: 19,
                    color: optionColor,
                  ),

                  SizedBox(width: spacing.sm),
                ],

                // OPTION TEXT
                Expanded(
                  child: CustomTextWidget(
                    label: option.label,
                    color: optionColor,
                    fontSize: widget.textSize,
                    fontWeight: isSelected
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),

                // Sin indicador de selección.
              ],
            ),
          );
        }).toList();
      },

      // La opción seleccionada se obtiene del valor real
      // devuelto por el elemento del menú.
      onSelected: _selectOption,

      // ======================================================
      // DROPDOWN BUTTON
      // ======================================================

      child: Container(
        width: widget.expandHorizontal
            ? double.infinity
            : widget.pWidth,

        constraints: widget.expandHorizontal
            ? null
            : const BoxConstraints(
                minWidth: 100,
              ),

        height: widget.pHeight ?? 48,

        padding: EdgeInsets.symmetric(
          horizontal: widget.internalPadding ?? spacing.md,
        ),

        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: radius,

          border: Border.all(
            color: borderColor,
          ),

          boxShadow: context.shadows.xs(),
        ),

        child: Row(
  mainAxisSize: MainAxisSize.min,
  children: [

    // SELECTED TEXT
    Flexible(
      fit: FlexFit.loose,
      child: CustomTextWidget(
        label: selectedOption?.label ?? widget.hintText,

        color: selectedOption != null
            ? textColor
            : textColor.withValues(alpha: 0.55),

        fontSize: widget.textSize,

        fontWeight: selectedOption != null
            ? FontWeight.w500
            : FontWeight.normal,
      ),
    ),

    SizedBox(width: spacing.sm),

    // ARROW ICON
    Icon(
      widget.icon,
      size: widget.iconSize,
      color: widget.enabled
          ? iconColor
          : iconColor.withValues(alpha: 0.35),
    ),
  ],
),
      ),
    );

    // ========================================================
    // RESPONSIVE WIDTH
    // ========================================================

    return SizedBox(
      width: widget.expandHorizontal
          ? double.infinity
          : widget.pWidth,
      child: dropdown,
    );
  }
}
