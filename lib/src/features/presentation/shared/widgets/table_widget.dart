
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

/// Definicion de una columna para [DataTableView].
///
/// Usa [value] para mostrar texto simple, o [cell] para un widget
/// personalizado (chips de estado, avatares, botones, etc.).
class TableColumnDef<T> {
  const TableColumnDef({
    required this.label,
    this.value,
    this.cell,
    this.sortBy,
    this.sortable = true,
    this.width = 160,
    this.alignment = Alignment.centerLeft,
    this.headerColor,
    this.cellColor,
  }) : assert(
          value != null || cell != null,
          'Cada columna necesita value o cell',
        );

  final String label;
  final Object? Function(T item)? value;
  final Widget Function(BuildContext context, T item)? cell;
  final Comparable<dynamic>? Function(T item)? sortBy;
  final bool sortable;
  final double width;
  final Alignment alignment;
  final Color? headerColor;
  final Color? cellColor;
}

/// Tabla generica: recibe cualquier List<T> y las columnas que quieras
/// mostrar. Soporta ordenamiento, seleccion con checkbox y scroll horizontal.
class DataTableView<T> extends StatefulWidget {
  const DataTableView({
    super.key,
    required this.items,
    required this.columns,
    this.selectable = false,
    this.onSelectionChanged,
    this.onRowTap,
    this.rowHeight = 56,
    this.headerHeight = 48,
    this.headerFontSize,
    this.cellFontSize,
    this.headerFontWeight = FontWeight.w700,
    this.cellFontWeight = FontWeight.normal,
    this.striped = false,
    this.decorated = true,
    this.emptyText = 'Sin datos',
    this.horizontalScroll = true,
    this.verticalScroll = true,
  });

  final List<T> items;
  final List<TableColumnDef<T>> columns;

  final bool selectable;
  final ValueChanged<List<T>>? onSelectionChanged;
  final ValueChanged<T>? onRowTap;

  final double rowHeight;
  final double headerHeight;

  /// Tamaño de letra de los titulos de las columnas.
  final double? headerFontSize;

  /// Tamaño de letra de las celdas.
  final double? cellFontSize;

  /// Peso de letra de los encabezados.
  final FontWeight headerFontWeight;

  /// Peso de letra de las celdas.
  final FontWeight cellFontWeight;

  final bool striped;
  final bool decorated;
  final String emptyText;
  final bool horizontalScroll;
  final bool verticalScroll;

  @override
  State<DataTableView<T>> createState() => _DataTableViewState<T>();
}

class _DataTableViewState<T> extends State<DataTableView<T>> {
  static const double _checkWidth = 52;

  int? _sortIndex;
  bool _ascending = true;

  final Set<T> _selected = {};
  final ScrollController _hController = ScrollController();

  @override
  void dispose() {
    _hController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant DataTableView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (_selected.isNotEmpty) {
      final before = _selected.length;
      _selected.retainAll(widget.items);

      if (_selected.length != before) {
        _notifySelection();
      }
    }
  }

  void _notifySelection() {
    widget.onSelectionChanged?.call(_selected.toList());
  }

  Object? _sortKey(TableColumnDef<T> column, T item) {
    return column.sortBy != null
        ? column.sortBy!(item)
        : column.value?.call(item);
  }

  int _compare(Object? a, Object? b) {
    if (a == null && b == null) return 0;
    if (a == null) return -1;
    if (b == null) return 1;

    if (a is Comparable &&
        b is Comparable &&
        a.runtimeType == b.runtimeType) {
      return a.compareTo(b);
    }

    return a.toString().toLowerCase().compareTo(
          b.toString().toLowerCase(),
        );
  }

  List<T> _sortedItems() {
    final index = _sortIndex;

    if (index == null) return widget.items;

    final column = widget.columns[index];
    final list = [...widget.items];

    list.sort((a, b) {
      final result = _compare(
        _sortKey(column, a),
        _sortKey(column, b),
      );

      return _ascending ? result : -result;
    });

    return list;
  }

  void _onSort(int index) {
    setState(() {
      if (_sortIndex == index) {
        _ascending = !_ascending;
      } else {
        _sortIndex = index;
        _ascending = true;
      }
    });
  }

  void _toggleAll(bool? value) {
    setState(() {
      if (value == true) {
        _selected.addAll(widget.items);
      } else {
        _selected.clear();
      }
    });

    _notifySelection();
  }

  void _toggleOne(T item, bool? value) {
    setState(() {
      if (value == true) {
        _selected.add(item);
      } else {
        _selected.remove(item);
      }
    });

    _notifySelection();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final radius = BorderRadius.circular(spacing.radiusLg);

    final rows = _sortedItems();

    final table = LayoutBuilder(
      builder: (context, constraints) {
        final baseTotal = widget.columns.fold<double>(
              0,
              (sum, column) => sum + column.width,
            ) +
            (widget.selectable ? _checkWidth : 0);

        final available = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : baseTotal;

        final columnBaseTotal = baseTotal -
            (widget.selectable ? _checkWidth : 0);

        final scale = (available > baseTotal || !widget.horizontalScroll)
            ? (available - (widget.selectable ? _checkWidth : 0)) /
                columnBaseTotal
            : 1.0;

        final widths = [
          for (final column in widget.columns) column.width * scale,
        ];

        final totalWidth = widths.fold<double>(
              0,
              (sum, width) => sum + width,
            ) +
            (widget.selectable ? _checkWidth : 0);

        final scrollV =
            widget.verticalScroll && constraints.hasBoundedHeight;

        final Widget body;

        if (rows.isEmpty) {
          final empty = Padding(
            padding: EdgeInsets.all(spacing.lg),
            child: Center(
              child: CustomTextWidget(
                label: widget.emptyText,
                fontSize: widget.cellFontSize,
                fontWeight: widget.cellFontWeight,
              ),
            ),
          );

          body = scrollV ? Expanded(child: empty) : empty;
        } else {
          final list = ListView.builder(
            shrinkWrap: !scrollV,
            physics: scrollV
                ? null
                : const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: rows.length,
            itemBuilder: (context, index) {
              return _buildRow(
                context,
                index,
                rows[index],
                widths,
              );
            },
          );

          body = scrollV ? Expanded(child: list) : list;
        }

        final tableColumn = SizedBox(
          width: totalWidth,
          child: Column(
            mainAxisSize:
                scrollV ? MainAxisSize.max : MainAxisSize.min,
            children: [
              _buildHeader(context, rows, widths),
              body,
            ],
          ),
        );

        if (!widget.horizontalScroll) return tableColumn;

        return ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            dragDevices: {
              PointerDeviceKind.touch,
              PointerDeviceKind.mouse,
              PointerDeviceKind.trackpad,
            },
          ),
          child: Scrollbar(
            controller: _hController,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _hController,
              scrollDirection: Axis.horizontal,
              child: tableColumn,
            ),
          ),
        );
      },
    );

    if (!widget.decorated) return table;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: radius,
        border: Border.all(color: colors.border),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: table,
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    List<T> rows,
    List<double> widths,
  ) {
    final colors = context.colors;
    final spacing = context.spacing;

    final allSelected =
        rows.isNotEmpty && _selected.length == rows.length;

    final someSelected = _selected.isNotEmpty && !allSelected;

    return Container(
      height: widget.headerHeight,
      decoration: BoxDecoration(
        color: colors.secondary.withAlpha(125),
        border: Border(
          bottom: BorderSide(color: colors.border),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.selectable)
            SizedBox(
              width: _checkWidth,
              child: Checkbox(
                tristate: true,
                value: allSelected
                    ? true
                    : (someSelected ? null : false),
                onChanged: (value) => _toggleAll(value ?? false),
              ),
            ),
          for (int i = 0; i < widget.columns.length; i++)
            _headerCell(
              context,
              i,
              widths[i],
              spacing.md,
            ),
        ],
      ),
    );
  }

  Widget _headerCell(
    BuildContext context,
    int index,
    double width,
    double padding,
  ) {
    final column = widget.columns[index];
    final active = _sortIndex == index;

    final icon = !column.sortable
        ? null
        : Icon(
            active
                ? (_ascending
                    ? Icons.arrow_upward
                    : Icons.arrow_downward)
                : Icons.unfold_more,
            size: 16,
            color: active
                ? context.colors.onSecondary
                : context.colors.border,
          );

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: CustomTextWidget(
            label: column.label,
            fontSize: widget.headerFontSize,
            fontWeight: widget.headerFontWeight,
            textAlign: TextAlign.start,
          ),
        ),
        if (icon != null) ...[
          const SizedBox(width: 4),
          icon,
        ],
      ],
    );

    return SizedBox(
      width: width,
      child: Material(
        color: column.headerColor ?? Colors.transparent,
        child: InkWell(
          onTap: column.sortable ? () => _onSort(index) : null,
          child: Container(
            alignment: column.alignment,
            padding: EdgeInsets.symmetric(horizontal: padding),
            child: content,
          ),
        ),
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    int index,
    T item,
    List<double> widths,
  ) {
    final colors = context.colors;
    final spacing = context.spacing;
    final selected = _selected.contains(item);

    Color? background;

    if (selected) {
      background = colors.primary.withValues(alpha: 0.08);
    } else if (widget.striped && index.isOdd) {
      background = colors.background.withValues(alpha: 0.5);
    }

    return InkWell(
      onTap: widget.onRowTap == null
          ? null
          : () => widget.onRowTap!(item),
      child: Container(
        height: widget.rowHeight,
        decoration: BoxDecoration(
          color: background,
          border: Border(
            bottom: BorderSide(color: colors.border),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.selectable)
              SizedBox(
                width: _checkWidth,
                child: Checkbox(
                  value: selected,
                  onChanged: (value) => _toggleOne(item, value),
                ),
              ),
            for (int i = 0; i < widget.columns.length; i++)
              Container(
                width: widths[i],
                color: widget.columns[i].cellColor,
                alignment: widget.columns[i].alignment,
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.md,
                ),
                child: _cellContent(
                  context,
                  widget.columns[i],
                  item,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _cellContent(
    BuildContext context,
    TableColumnDef<T> column,
    T item,
  ) {
    if (column.cell != null) {
      return column.cell!(context, item);
    }

    return CustomTextWidget(
      label: '${column.value!(item) ?? ''}',
      fontSize: widget.cellFontSize,
      fontWeight: widget.cellFontWeight,
    );
  }
}
