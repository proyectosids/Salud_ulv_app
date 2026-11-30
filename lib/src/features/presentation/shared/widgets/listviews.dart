import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/core/usecase/group/group_progress.dart'; // UC-402
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/group_cover.dart'; // UC-402 (podio)
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/group_formatters.dart'; // UC-401
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart'; // UC-401

enum RowOrientation { horizontal, vertical }

class CustomListView extends StatelessWidget {
  final List<Widget> widgets;
  final RowOrientation orientation;
  final double? spacing;
  final double? runSpacing;
  final bool scrollable;
  final EdgeInsetsGeometry padding;
  final CrossAxisAlignment crossAxisAlignment;
  final WrapAlignment wrapAlignment;
  final bool addContentPadding;
  final int lines;
  final ScrollController? controller;
  final bool keepAlives;

  /// Horizontal mode: height of each line.
  /// A horizontal ListView can't size itself to its content.
  final double height;

  /// Vertical mode: width of each line, used only when the parent
  /// gives no width bound (e.g. inside a Row).
  final double width;

  const CustomListView({
    super.key,
    required this.widgets,
    this.orientation = RowOrientation.horizontal,
    this.spacing = 20,
    this.runSpacing,
    this.scrollable = true,
    this.padding = EdgeInsets.zero,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.wrapAlignment = WrapAlignment.start,
    this.addContentPadding = false,
    this.lines = 1,
    this.controller,
    this.keepAlives = true,
    this.height = 120,
    this.width = 150,
  }) : assert(lines > 0, 'lines debe ser al menos 1');

  @override
  Widget build(BuildContext context) {
    if (widgets.isEmpty) return const SizedBox.shrink();

    final effectiveSpacing = spacing ?? context.spacing.md;
    final effectiveRunSpacing = runSpacing ?? effectiveSpacing;
    final isHorizontal = orientation == RowOrientation.horizontal;

    Widget buildSingleLine(
      List<Widget> lineWidgets, {
      ScrollController? lineController,
    }) {
      if (scrollable) {
        final list = ListView.separated(
          controller: lineController,
          scrollDirection: isHorizontal ? Axis.horizontal : Axis.vertical,
          // Vertical: size to content. Horizontal: height comes from the SizedBox.
          shrinkWrap: !isHorizontal,
          clipBehavior: Clip.hardEdge,
          addAutomaticKeepAlives: keepAlives,
          padding: !addContentPadding
              ? EdgeInsets.zero
              : isHorizontal
              ? EdgeInsets.symmetric(
                  vertical: effectiveSpacing * 1.5,
                  horizontal: 4,
                )
              : EdgeInsets.symmetric(horizontal: effectiveSpacing, vertical: 4),
          itemCount: lineWidgets.length,
          itemBuilder: (context, i) {
            return Align(
              alignment: _alignmentFor(crossAxisAlignment, isHorizontal),
              widthFactor: isHorizontal ? 1 : null,
              heightFactor: isHorizontal ? null : 1,
              child: lineWidgets[i],
            );
          },
          separatorBuilder: (_, _) => isHorizontal
              ? SizedBox(width: effectiveSpacing)
              : SizedBox(height: effectiveSpacing),
        );

        if (isHorizontal) {
          return SizedBox(height: height, child: list);
        }

        // Vertical + shrinkWrap needs a bounded width.
        return LayoutBuilder(
          builder: (context, constraints) => constraints.hasBoundedWidth
              ? list
              : SizedBox(width: width, child: list),
        );
      }

      return Wrap(
        direction: isHorizontal ? Axis.horizontal : Axis.vertical,
        spacing: effectiveSpacing,
        runSpacing: effectiveSpacing,
        alignment: wrapAlignment,
        crossAxisAlignment: isHorizontal
            ? WrapCrossAlignment.center
            : WrapCrossAlignment.start,
        children: lineWidgets,
      );
    }

    /// Vertical multi-line: a column of items.
    Widget buildColumn(List<Widget> items) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAxisAlignment,
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) SizedBox(height: effectiveSpacing),
            items[i],
          ],
        ],
      );
    }

    Widget content;

    if (lines <= 1) {
      content = buildSingleLine(widgets, lineController: controller);
    } else {
      final perLine = (widgets.length / lines).ceil();
      final chunks = <List<Widget>>[];

      for (int i = 0; i < widgets.length; i += perLine) {
        chunks.add(widgets.sublist(i, (i + perLine).clamp(0, widgets.length)));
      }

      if (isHorizontal) {
        final lineWidgets = <Widget>[];
        for (int i = 0; i < chunks.length; i++) {
          // The controller is only used with a single line.
          lineWidgets.add(buildSingleLine(chunks[i]));
          if (i != chunks.length - 1) {
            lineWidgets.add(SizedBox(height: effectiveRunSpacing));
          }
        }

        content = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: crossAxisAlignment,
          children: lineWidgets,
        );
      } else {
        // Vertical: every column takes an equal share of the available
        // width (Expanded), so the tiles fill the space and stay centered.
        final columns = <Widget>[];
        for (int i = 0; i < chunks.length; i++) {
          columns.add(Expanded(child: buildColumn(chunks[i])));
          if (i != chunks.length - 1) {
            columns.add(SizedBox(width: effectiveRunSpacing));
          }
        }

        // If the parent gives no width bound, Expanded can't work:
        // fall back to a fixed width per column.
        final row = LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.hasBoundedWidth) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: columns,
              );
            }

            return Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int i = 0; i < chunks.length; i++) ...[
                  if (i > 0) SizedBox(width: effectiveRunSpacing),
                  SizedBox(width: width, child: buildColumn(chunks[i])),
                ],
              ],
            );
          },
        );

        // Scroll the whole block as one so it never overflows.
        content = scrollable
            ? SingleChildScrollView(
                controller: controller,
                clipBehavior: Clip.hardEdge,
                child: row,
              )
            : row;
      }
    }

    return Padding(padding: padding, child: content);
  }

  Alignment _alignmentFor(CrossAxisAlignment a, bool isHorizontal) {
    switch (a) {
      case CrossAxisAlignment.start:
        return isHorizontal ? Alignment.topCenter : Alignment.centerLeft;
      case CrossAxisAlignment.end:
        return isHorizontal ? Alignment.bottomCenter : Alignment.centerRight;
      default:
        return Alignment.center;
    }
  }
}





















// UC-402: ranking del grupo en la actividad y el periodo elegidos. De cada
// compañero solo el nombre y sus cifras; la lista la desplaza la pantalla.
// CAMBIO (podio): recibe los lugares ya calculados (la lista empieza después
// del podio), muestra iniciales y resalta la fila propia.
class MembersList extends StatelessWidget {
  final List<({int place, RankedMember entry})> rows;

  const MembersList({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.symmetric(vertical: context.spacing.sm),
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final (:place, :entry) = rows[index];
        final member = entry.member;

        return ListTile(
          selected: member.isMe,
          selectedTileColor: context.colors.softFill,
          selectedColor: context.colors.textPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(context.spacing.radiusMd),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 4,
          ),

          // Quien no tiene registros no ocupa posición.
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 24,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    entry.activity == null ? '–' : '$place',
                    style: TextStyle(color: context.colors.textSecondary),
                  ),
                ),
              ),
              SizedBox(width: context.spacing.xs),
              InitialsAvatar(
                text: initialsOf(member),
                size: 36,
                fill: member.isMe ? context.colors.surface : null,
              ),
            ],
          ),

          title: Text(
            member.isMe ? '${member.fullName} (tú)' : member.fullName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),

          trailing: _MemberFigure(entry: entry),
        );
      },
    );
  }
}

class _MemberFigure extends StatelessWidget {
  final RankedMember entry;

  const _MemberFigure({required this.entry});

  @override
  Widget build(BuildContext context) {
    final activity = entry.activity;
    if (activity == null) {
      return Text('Sin registros', style: TextStyle(color: context.colors.textSecondary));
    }

    // Se muestra lo que define el orden: pasos en caminata, km en lo demás.
    return Text(
      formatActivityFigure(entry.type, activity),
      style: TextStyle(color: context.colors.textPrimary, fontWeight: FontWeight.w700),
    );
  }
}
