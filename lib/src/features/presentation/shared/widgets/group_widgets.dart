import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/usecase/group/group_progress.dart';
import 'package:salud_ulv_app/src/core/repositories/services/group_image_repo.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/group_cover.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/group_podium.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/group_progress_card.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/tab_bar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_cards.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/listviews.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/popups.dart';

// UC-401 · WIDGETS COMPARTIDOS DE LOS GRUPOS (archivo nuevo)

FaIconData activityGroupIcon(ActivityGroupType type) => switch (type) {
  ActivityGroupType.walk => FontAwesomeIcons.personWalking,
  ActivityGroupType.running => FontAwesomeIcons.personRunning,
  ActivityGroupType.cycling => FontAwesomeIcons.personBiking,
};

/// Diálogo de confirmación antes de registrarse o salir de un grupo.
Future<void> confirmGroupAction(
  BuildContext context, {
  required String title,
  required String message,
  required String okLabel,
  required VoidCallback onConfirm,
}) {
  return CustomDialog.show<void>(
    context,
    title: title,
    icon: Icons.groups,
    showActions: true,
    okLabel: okLabel,
    onOkPressed: onConfirm,
    // Text y no CustomTextWidget: este corta a las 4 líneas y el nombre del
    // grupo y la advertencia deben leerse completos.
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: context.colors.textPrimary,
        fontSize: context.fontsSize.body,
        height: 1.4,
      ),
    ),
  );
}

/// "No se pudieron cargar los grupos" con botón para reintentar.
class GroupErrorView extends StatelessWidget {
  const GroupErrorView({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    // Siempre desplazable y a toda la altura: así se puede jalar para recargar.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Padding(
        padding: EdgeInsets.all(context.spacing.lg),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: context.spacing.xxl,
              color: context.colors.textSecondary,
            ),
            SizedBox(height: context.spacing.md),
            CustomTextWidget(
              label: 'No se pudieron cargar los grupos',
              fontSize: context.fontsSize.title,
              fontWeight: FontWeight.w700,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: context.spacing.sm),
            CustomTextWidget(
              label: message,
              fontSize: context.fontsSize.body,
              color: context.colors.textSecondary,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: context.spacing.lg),
            SimpleButton(label: 'Reintentar', onPressed: onRetry),
          ],
        ),
          ),
        ),
      ),
    );
  }
}

/// Un grupo dentro de una lista para elegir.
class GroupOptionTile extends StatelessWidget {
  const GroupOptionTile({
    super.key,
    required this.leading,
    required this.title,
    required this.trailing,
    this.subtitle,
    this.onTap,
  });

  final Widget leading;
  final String title;
  final String? subtitle;
  final IconData trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Padding(
      padding: EdgeInsets.only(bottom: context.spacing.sm),
      child: ListTile(
        tileColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.spacing.radiusMd),
          // CAMBIO (toques suaves): borde teñido e icono en un círculo.
          side: BorderSide(color: colors.softBorder),
        ),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.softFill,
          ),
          alignment: Alignment.center,
          child: IconTheme.merge(
            data: IconThemeData(color: colors.onSoftFill),
            child: leading,
          ),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: context.fontsSize.body,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: subtitle == null || subtitle!.isEmpty
            ? null
            : Text(
                subtitle!,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: context.fontsSize.caption,
                ),
              ),
        trailing: Icon(trailing, color: colors.textSecondary),
        onTap: onTap,
      ),
    );
  }
}

/// UC-402: portada del grupo, selector de actividad (si el grupo muestra
/// varias) y de semana, mes o año, sumatoria con gráficas, podio y ranking.
class GroupRoster extends StatefulWidget {
  const GroupRoster({
    super.key,
    required this.title,
    required this.progress,
    required this.members,
    this.subtitle = '',
    this.image,
    this.images,
  });

  final String title;
  final String subtitle;
  final GroupProgress? progress;
  final List<GroupParticipant> members;
  /// UC-403: imagen que le toca al grupo y de dónde se carga.
  final GroupImageRef? image;
  final IGroupImageRepo? images;

  /// Cuántos se listan después del podio antes de pedir "Ver todos".
  static const listPreview = 5;

  @override
  State<GroupRoster> createState() => _GroupRosterState();
}

class _GroupRosterState extends State<GroupRoster> {
  ProgressPeriod _period = ProgressPeriod.week;
  int _type = 0;
  bool _showAll = false;

  // Otro periodo o actividad: la lista vuelve a mostrarse recortada.
  void _choose(VoidCallback change) => setState(() {
    change();
    _showAll = false;
  });

  @override
  Widget build(BuildContext context) {
    final secondary = context.colors.textSecondary;
    final progress = widget.progress;
    final types = progress?.types ?? const <ActivityGroupType>[];
    final type = types.isEmpty ? null : types[_type.clamp(0, types.length - 1)];

    // El año solo se ofrece si la API ya lo envía.
    final periods = [
      (ProgressPeriod.week, 'Semana'),
      (ProgressPeriod.month, 'Mes'),
      if (progress?.year != null) (ProgressPeriod.year, 'Año'),
    ];
    final period = periods.any((item) => item.$1 == _period) ? _period : ProgressPeriod.week;
    final ranking = rankMembers(widget.members, type ?? ActivityGroupType.walk, period);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupCover(
          title: widget.title,
          subtitle: widget.subtitle,
          memberCount: widget.members.length,
          image: widget.image,
          images: widget.images,
        ),
        SizedBox(height: context.spacing.sm),
        CustomTextWidget(
          label: 'Las actividades se envían al abrir la app y a las 12 am.',
          fontSize: context.fontsSize.details,
          color: secondary,
        ),
        SizedBox(height: context.spacing.md),
        if (progress != null && type != null) ...[
          if (types.length > 1) ...[
            CustomTabBar(
              initialIndex: _type,
              tabs: [
                for (var i = 0; i < types.length; i++)
                  TabItem(label: activityTypeLabel(types[i]), onTap: () => _choose(() => _type = i)),
              ],
            ),
            SizedBox(height: context.spacing.sm),
          ],
          CustomTabBar(
            initialIndex: period.index,
            tabs: [
              for (final (value, label) in periods)
                TabItem(label: label, onTap: () => _choose(() => _period = value)),
            ],
          ),
          SizedBox(height: context.spacing.md),
          GroupProgressCard(
            progress: progress,
            members: widget.members,
            type: type,
            period: period,
          ),
          SizedBox(height: context.spacing.md),
          GroupTrendCard(progress: progress, type: type, period: period),
        ],
        ..._buildRanking(ranking),
      ],
    );
  }

  // Podio de los tres primeros y, debajo, los demás. La fila propia siempre se
  // ve, aunque la lista esté recortada.
  List<Widget> _buildRanking(List<RankedMember> ranking) {
    final podium = podiumOf(ranking);
    final rest = [
      for (var i = podium.length; i < ranking.length; i++) (place: i + 1, entry: ranking[i]),
    ];
    final preview = rest.take(GroupRoster.listPreview).toList();
    final visible = _showAll
        ? rest
        : [...preview, ...rest.skip(preview.length).where((row) => row.entry.member.isMe)];
    final hidden = rest.length > visible.length;

    return [
      ActivitySectionCard(
        title: 'Top 3',
        child: GroupPodium(podium: podium),
      ),
      SizedBox(height: context.spacing.md),
      ActivitySectionCard(
        title: 'Integrantes (${widget.members.length})',
        // Material propio: los ListTile pintan su toque sobre él.
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              if (rest.isNotEmpty) MembersList(rows: visible),
              if (hidden || (_showAll && rest.length > GroupRoster.listPreview))
                TextButton(
                  onPressed: () => setState(() => _showAll = !_showAll),
                  style: TextButton.styleFrom(foregroundColor: context.colors.softTitle),
                  child: Text(_showAll ? 'Ver menos' : 'Ver todos'),
                ),
            ],
          ),
        ),
      ),
      SizedBox(height: context.spacing.md),
    ];
  }
}
