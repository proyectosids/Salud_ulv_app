
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

// ─────────────────────────────────────────────────────────
// Controller
// ─────────────────────────────────────────────────────────

class RulerPickerController extends ValueNotifier<double> {
  RulerPickerController({
    required this.min,
    required this.max,
    required double initialValue,
  }) : super(initialValue.clamp(min, max).toDouble());

  final double min;
  final double max;

  void Function(double value)? _onExternalSet;

  @override
  set value(double newValue) {
    final clamped = newValue.clamp(min, max).toDouble();

    super.value = clamped;
    _onExternalSet?.call(clamped);
  }
}

// ─────────────────────────────────────────────────────────
// NumericRulerPicker
// ─────────────────────────────────────────────────────────

class NumericRulerPicker extends StatefulWidget {
  const NumericRulerPicker({
    super.key,
    required this.controller,
    this.onChanged,
    this.step = 1,
    this.suffix = '',
    this.height = 80,
    this.isVertical = false,
    this.isCircular = false,
    this.verticalHeight = 120,
    this.verticalWidth = 80,
    this.circularHeight = 190,
    this.itemExtent = 10,

    // Colores generales.
    this.activeColor,
    this.inactiveColor,
    this.textColor,

    // Indicador.
    this.indicatorWidth = 3.5,
    this.indicatorHeight = 55,
    this.indicatorTop = 32,
    this.indicatorColor,

    // Marcas.
    this.tickWidth = 4,
    this.majorTickLength = 32,
    this.midTickLength = 22,
    this.minorTickLength = 14,

    // Colores de marcas.
    this.majorTickColor,
    this.midTickColor,
    this.minorTickColor,

    // Título.
    this.title,
  });

  final RulerPickerController controller;
  final ValueChanged<double>? onChanged;

  // Configuración de valores.
  final double step;
  final String suffix;

  // Orientación.
  final bool isVertical;
  final bool isCircular;

  // Dimensiones generales.
  final double height;
  final double verticalHeight;
  final double verticalWidth;
  final double circularHeight;
  final double itemExtent;

  // Colores generales.
  final Color? activeColor;
  final Color? inactiveColor;
  final Color? textColor;

  // ───────────────────────────────────────────────────────
  // Indicador central
  // ───────────────────────────────────────────────────────

  final double indicatorWidth;
  final double indicatorHeight;
  final double indicatorTop;
  final Color? indicatorColor;

  // ───────────────────────────────────────────────────────
  // Longitud y grosor de marcas
  // ───────────────────────────────────────────────────────

  final double tickWidth;

  final double majorTickLength;
  final double midTickLength;
  final double minorTickLength;

  // ───────────────────────────────────────────────────────
  // Colores individuales de las marcas
  // ───────────────────────────────────────────────────────

  final Color? majorTickColor;
  final Color? midTickColor;
  final Color? minorTickColor;

  // Título.
  final String? title;

  @override
  State<NumericRulerPicker> createState() =>
      _NumericRulerPickerState();
}

// ─────────────────────────────────────────────────────────
// State
// ─────────────────────────────────────────────────────────

class _NumericRulerPickerState extends State<NumericRulerPicker> {
  late ScrollController _scrollController;

  late int _itemCount;

  bool _isInternalScroll = false;

  @override
  void initState() {
    super.initState();

    _calculateItemCount();

    _scrollController = ScrollController();

    widget.controller._onExternalSet = _onExternalValueChanged;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _scrollToValue(
        widget.controller.value,
        animated: false,
      );
    });
  }

  // ───────────────────────────────────────────────────────
  // Cálculos
  // ───────────────────────────────────────────────────────

  void _calculateItemCount() {
    if (widget.step <= 0) {
      _itemCount = 1;
      return;
    }

    final range = widget.controller.max -
        widget.controller.min;

    _itemCount = (range / widget.step).round() + 1;

    if (_itemCount < 1) {
      _itemCount = 1;
    }
  }

  int _valueToIndex(double value) {
    if (widget.step <= 0) return 0;

    final index = ((value - widget.controller.min) /
            widget.step)
        .round();

    return index.clamp(0, _itemCount - 1);
  }

  double _indexToValue(int index) {
    final value = widget.controller.min +
        (index * widget.step);

    return double.parse(value.toStringAsFixed(10))
        .clamp(
          widget.controller.min,
          widget.controller.max,
        )
        .toDouble();
  }

  String _formatValue(double value) {
    final clean = double.parse(value.toStringAsFixed(10));

    if (clean == clean.roundToDouble()) {
      return clean.round().toString();
    }

    return clean.toString();
  }

  // ───────────────────────────────────────────────────────
  // Clasificación de marcas
  // ───────────────────────────────────────────────────────

  bool _isMajor(int index) => index % 10 == 0;

  bool _isMid(int index) => index % 5 == 0;

  double _tickLength(int index) {
    if (_isMajor(index)) {
      return widget.majorTickLength;
    }

    if (_isMid(index)) {
      return widget.midTickLength;
    }

    return widget.minorTickLength;
  }

  Color _tickColor(
    int index,
    Color defaultColor,
  ) {
    if (_isMajor(index)) {
      return widget.majorTickColor ??
          widget.inactiveColor ??
          defaultColor;
    }

    if (_isMid(index)) {
      return widget.midTickColor ??
          widget.inactiveColor ??
          defaultColor;
    }

    return widget.minorTickColor ??
        widget.inactiveColor ??
        defaultColor;
  }

  // ───────────────────────────────────────────────────────
  // Sincronización del controller
  // ───────────────────────────────────────────────────────

  void _onExternalValueChanged(double value) {
    if (!mounted || _isInternalScroll) return;

    _scrollToValue(value, animated: true);
  }

  void _scrollToValue(
    double value, {
    required bool animated,
  }) {
    if (!_scrollController.hasClients ||
        widget.itemExtent <= 0) {
      return;
    }

    final index = _valueToIndex(value);

    final targetOffset = index * widget.itemExtent;

    final maxOffset =
        _scrollController.position.maxScrollExtent;

    final safeOffset = targetOffset.clamp(
      0.0,
      maxOffset,
    );

    if (animated) {
      _scrollController.animateTo(
        safeOffset,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    } else {
      _scrollController.jumpTo(safeOffset);
    }
  }

  void _handleScrollUpdate(double offset) {
    if (widget.itemExtent <= 0) return;

    final index = (offset / widget.itemExtent)
        .round()
        .clamp(0, _itemCount - 1);

    final value = _indexToValue(index);

    if (value == widget.controller.value) return;

    _isInternalScroll = true;

    widget.controller.value = value;

    _isInternalScroll = false;

    widget.onChanged?.call(value);
  }

  // ───────────────────────────────────────────────────────
  // Actualización del widget
  // ───────────────────────────────────────────────────────

  @override
  void didUpdateWidget(
    covariant NumericRulerPicker oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    final controllerChanged =
        oldWidget.controller != widget.controller;

    final rangeChanged =
        oldWidget.controller.min != widget.controller.min ||
        oldWidget.controller.max != widget.controller.max;

    final orientationChanged =
        oldWidget.isVertical != widget.isVertical ||
        oldWidget.isCircular != widget.isCircular;

    final stepChanged = oldWidget.step != widget.step;

    if (controllerChanged) {
      oldWidget.controller._onExternalSet = null;
    }

    if (orientationChanged) {
      final oldController = _scrollController;

      _scrollController = ScrollController();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        oldController.dispose();
      });
    }

    if (controllerChanged || rangeChanged || stepChanged) {
      _calculateItemCount();
    }

    widget.controller._onExternalSet =
        _onExternalValueChanged;

    if (orientationChanged ||
        controllerChanged ||
        rangeChanged ||
        stepChanged) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        _scrollToValue(
          widget.controller.value,
          animated: false,
        );
      });
    }
  }

  @override
  void dispose() {
    widget.controller._onExternalSet = null;
    _scrollController.dispose();

    super.dispose();
  }

  // ───────────────────────────────────────────────────────
  // BUILD
  // ───────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (widget.isCircular) {
      return _buildCircularLayout();
    }

    if (widget.isVertical) {
      return _buildVerticalLayout();
    }

    return _buildHorizontalLayout();
  }

  // ───────────────────────────────────────────────────────
  // Información compartida
  // ───────────────────────────────────────────────────────

  Widget _buildInfo({required bool alignLeft}) {
    final colors = context.colors;

    return ValueListenableBuilder<double>(
      valueListenable: widget.controller,
      builder: (context, value, _) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: alignLeft
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            CustomTextWidget(
              label: '${_formatValue(value)}${widget.suffix}',
              fontSize: context.fontsSize.headline,
              color: widget.textColor ?? colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),

            SizedBox(height: context.spacing.xs),

            CustomTextWidget(
              label: widget.title ?? '',
              fontSize: context.fontsSize.caption,
            ),
          ],
        );
      },
    );
  }

  // ───────────────────────────────────────────────────────
  // Horizontal
  // ───────────────────────────────────────────────────────

  Widget _buildHorizontalLayout() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildInfo(alignLeft: false),

        SizedBox(height: context.spacing.xs),

        SizedBox(
          height: widget.height,
          child: _buildRuler(),
        ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────
  // Vertical
  // ───────────────────────────────────────────────────────

  Widget _buildVerticalLayout() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: _buildInfo(alignLeft: true),
          ),
        ),

        SizedBox(width: context.spacing.md),

        SizedBox(
          width: widget.verticalWidth,
          height: widget.verticalHeight,
          child: _buildRuler(),
        ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────
  // Circular
  // ───────────────────────────────────────────────────────

  Widget _buildCircularLayout() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildInfo(alignLeft: false),

        SizedBox(height: context.spacing.sm),

        SizedBox(
          width: double.infinity,
          height: widget.circularHeight,
          child: _buildCircularRuler(),
        ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────
  // Circular ruler animado
  // ───────────────────────────────────────────────────────

  Widget _buildCircularRuler() {
    final colors = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final sidePadding = math.max(
          0.0,
          (width - widget.itemExtent) / 2,
        );

        return Stack(
          alignment: Alignment.topCenter,
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification.metrics.axis == Axis.horizontal) {
                  _handleScrollUpdate(
                    notification.metrics.pixels,
                  );
                }

                return false;
              },
              child: AnimatedBuilder(
                animation: _scrollController,
                builder: (context, child) {
                  final offset = _scrollController.hasClients
                      ? _scrollController.offset
                      : 0.0;

                  return ListView.builder(
                    controller: _scrollController,
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.symmetric(
                      horizontal: sidePadding,
                    ),
                    itemCount: _itemCount,
                    itemExtent: widget.itemExtent,
                    itemBuilder: (context, index) {
                      return _buildCircularItem(
                        index: index,
                        offset: offset,
                        width: width, 
                      );
                    },
                  );
                },
              ),
            ),

            // Indicador fijo.
            Positioned(
              top: widget.indicatorTop,
              child: IgnorePointer(
                child: Container(
                  width: widget.indicatorWidth,
                  height: widget.indicatorHeight,
                  decoration: BoxDecoration(
                    color: widget.indicatorColor ??
                        widget.activeColor ??
                        colors.tertiary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ───────────────────────────────────────────────────────
  // Elementos curvos del ruler
  // ───────────────────────────────────────────────────────

  Widget _buildCircularItem({
    required int index,
    required double offset,
    required double width,
  }) {
    final colors = context.colors;

    final value = _indexToValue(index);

    final isMajor = _isMajor(index);

    // Distancia de la marca respecto al indicador.
    final distance = (index * widget.itemExtent) - offset;

    // Normalización respecto al centro.
    final maxDistance = math.max(
      widget.itemExtent,
      (width / 2) - (widget.itemExtent / 2),
    );

    final normalizedDistance =
        (distance.abs() / maxDistance).clamp(0.0, 1.0);

    // Curvatura: centro elevado y extremos descendentes.
    final curveDepth = widget.circularHeight * 0.28;

    final curveOffset = curveDepth *
        (1 - math.sqrt(
          1 - (normalizedDistance * normalizedDistance),
        ));

    final tickLength = _tickLength(index);

    final tickColor = _tickColor(
      index,
      colors.tertiary,
    );

    return SizedBox(
      width: widget.itemExtent,
      height: widget.circularHeight,
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minWidth: 0,
        maxWidth: 80,
        minHeight: 0,
        maxHeight: widget.circularHeight,
        child: Transform.translate(
          offset: Offset(0, curveOffset),
          child: SizedBox(
            width: math.max(widget.itemExtent, 56.0),
            child: Padding(
              padding: const EdgeInsets.only(top: 48),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Números principales.
                  if (isMajor)
                    CustomTextWidget(
                      label: _formatValue(value),
                      fontSize: context.fontsSize.caption,
                      color: widget.textColor ??
                          colors.textSecondary,
                    ),

                  const SizedBox(height: 10),

                  // Marcas de la regla.
                  Container(
                    width: widget.tickWidth,
                    height: tickLength,
                    decoration: BoxDecoration(
                      color: tickColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ───────────────────────────────────────────────────────
  // Regla horizontal / vertical original
  // ───────────────────────────────────────────────────────

  Widget _buildRuler() {
    final colors = context.colors;

    final vertical = widget.isVertical;

    final scrollAxis =
        vertical ? Axis.vertical : Axis.horizontal;

    return LayoutBuilder(
      builder: (context, constraints) {
        final mainExtent = vertical
            ? constraints.maxHeight
            : constraints.maxWidth;

        final sidePadding = math.max(
          0.0,
          (mainExtent - widget.itemExtent) / 2,
        );

        return Stack(
          alignment: vertical
              ? Alignment.centerRight
              : Alignment.center,
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification.metrics.axis == scrollAxis) {
                  _handleScrollUpdate(
                    notification.metrics.pixels,
                  );
                }

                return false;
              },
              child: ListView.builder(
                controller: _scrollController,
                scrollDirection: scrollAxis,
                physics: const ClampingScrollPhysics(),
                padding: vertical
                    ? EdgeInsets.symmetric(
                        vertical: sidePadding,
                      )
                    : EdgeInsets.symmetric(
                        horizontal: sidePadding,
                      ),
                itemCount: _itemCount,
                itemBuilder: (context, index) {
                  return vertical
                      ? _buildVerticalItem(index)
                      : _buildHorizontalItem(index);
                },
              ),
            ),

            // Indicador.
            IgnorePointer(
              child: Container(
                width: vertical
                    ? widget.indicatorHeight
                    : widget.indicatorWidth,
                height: vertical
                    ? widget.indicatorWidth
                    : widget.indicatorHeight,
                decoration: BoxDecoration(
                  color: widget.indicatorColor ??
                      widget.activeColor ??
                      colors.tertiary,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ───────────────────────────────────────────────────────
  // Horizontal item
  // ───────────────────────────────────────────────────────

  Widget _buildHorizontalItem(int index) {
    final colors = context.colors;

    final value = _indexToValue(index);

    final isMajor = _isMajor(index);

    final tickLength = _tickLength(index);

    final tickColor = _tickColor(
      index,
      colors.tertiary,
    );

    return SizedBox(
      width: widget.itemExtent,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isMajor)
              CustomTextWidget(
                label: _formatValue(value),
                fontSize: context.fontsSize.caption,
                color: widget.inactiveColor ?? colors.textPrimary,
              ),

            Container(
              width: widget.tickWidth,
              height: tickLength,
              color: tickColor,
            ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────────────────────────────────────
  // Vertical item
  // ───────────────────────────────────────────────────────

  Widget _buildVerticalItem(int index) {
    final colors = context.colors;

    final value = _indexToValue(index);

    final isMajor = _isMajor(index);

    final tickLength = _tickLength(index);

    final tickColor = _tickColor(
      index,
      colors.onSecondary,
    );

    return SizedBox(
      height: widget.itemExtent,
      child: OverflowBox(
        alignment: Alignment.centerRight,
        minWidth: 0,
        minHeight: 0,
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isMajor) ...[
              CustomTextWidget(
                label: _formatValue(value),
                fontSize: context.fontsSize.caption,
                color: widget.inactiveColor ?? colors.textPrimary,
              ),

              const SizedBox(width: 6),
            ],

            Container(
              width: tickLength,
              height: widget.tickWidth,
              color: tickColor,
            ),
          ],
        ),
      ),
    );
  }
}
