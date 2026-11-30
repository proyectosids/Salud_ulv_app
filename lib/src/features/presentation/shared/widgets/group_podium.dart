import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/usecase/group/group_progress.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/group_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/group_cover.dart';

// UC-402 · PODIO DE LOS TRES PRIMEROS (archivo nuevo)
// El primero al centro y más alto; segundo a la izquierda y tercero a la
// derecha. Sin actividad suficiente, el lugar queda vacío.

class GroupPodium extends StatelessWidget {
  const GroupPodium({super.key, required this.podium});

  /// De mayor a menor; a lo más tres.
  final List<RankedMember> podium;

  @override
  Widget build(BuildContext context) {
    RankedMember? at(int place) => place <= podium.length ? podium[place - 1] : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final place in const [2, 1, 3])
          Expanded(child: _Place(place: place, entry: at(place))),
      ],
    );
  }
}

class _Place extends StatelessWidget {
  const _Place({required this.place, required this.entry});

  final int place;
  final RankedMember? entry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final first = place == 1;
    final entry = this.entry;
    final height = switch (place) { 1 => 76.0, 2 => 54.0, _ => 40.0 };
    final pedestal = first ? colors.softFill : colors.softFillMid;
    final member = entry?.member;
    final name = member == null ? '' : _shortName(member);
    final value = entry == null ? '' : figureOf(entry);

    return Semantics(
      label: entry == null
          ? '$place.º lugar vacío'
          : '$place.º lugar: ${member!.isMe ? 'tú' : member.fullName}, $value',
      excludeSemantics: true,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: spacing.xs / 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (first && entry != null)
              Padding(
                padding: EdgeInsets.only(bottom: spacing.xs),
                child: FaIcon(FontAwesomeIcons.crown, size: 18, color: colors.warning),
              ),
            InitialsAvatar(
              text: member == null ? '—' : initialsOf(member),
              size: first ? 64 : 48,
              borderColor: first && entry != null ? colors.warning : null,
              fill: member == null ? colors.background : null,
            ),
            SizedBox(height: spacing.xs),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: context.fontsSize.caption,
                fontWeight: member?.isMe == true || first ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(color: colors.textSecondary, fontSize: context.fontsSize.details),
              ),
            ),
            SizedBox(height: spacing.xs),
            Container(
              height: height,
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: pedestal,
                borderRadius: BorderRadius.vertical(top: Radius.circular(spacing.radiusMd)),
              ),
              child: Text(
                '$place',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: first ? 26 : 20,
                  fontWeight: FontWeight.w800,
                  color: colors.readableOn(pedestal, preferred: colors.onSoftFill),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "Ana P." o, la persona que mira, "Ana (tú)".
  static String _shortName(GroupParticipant member) {
    final first = (member.firstname ?? '').trim();
    if (member.isMe) return '$first (tú)';
    final surname = (member.surname ?? '').trim();
    return surname.isEmpty ? first : '$first ${surname.substring(0, 1)}.';
  }
}

/// Lo que define el orden: pasos en caminata, kilómetros en lo demás.
String figureOf(RankedMember entry) => formatActivityFigure(entry.type, entry.activity);
