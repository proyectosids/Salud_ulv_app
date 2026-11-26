import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/usecase/group/group_progress.dart';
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
          side: BorderSide(color: colors.border),
        ),
        leading: leading,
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

/// UC-402: encabezado del grupo propio, selector de semana o mes (y de
/// actividad si el grupo muestra varias), sumatoria con gráficas y ranking.
class GroupRoster extends StatefulWidget {
  const GroupRoster({
    super.key,
    required this.title,
    required this.progress,
    required this.members,
    this.subtitle = '',
  });

  final String title;
  final String subtitle;
  final GroupProgress? progress;
  final List<GroupParticipant> members;

  @override
  State<GroupRoster> createState() => _GroupRosterState();
}

class _GroupRosterState extends State<GroupRoster> {
  ProgressPeriod _period = ProgressPeriod.week;
  int _type = 0;

  @override
  Widget build(BuildContext context) {
    final secondary = context.colors.textSecondary;
    final progress = widget.progress;
    final types = progress?.types ?? const <ActivityGroupType>[];
    final type = types.isEmpty ? null : types[_type.clamp(0, types.length - 1)];

    // CAMBIO (rediseño): las tarjetas son ActivitySectionCard; las fechas del
    // periodo pasan a la tarjeta del resumen.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ActivitySectionCard(
          title: widget.title,
          subtitle: widget.subtitle.isEmpty ? null : widget.subtitle,
          child: CustomTextWidget(
            label: 'Las actividades se envían al abrir la app y a las 12 am.',
            fontSize: context.fontsSize.details,
            color: secondary,
          ),
        ),
        SizedBox(height: context.spacing.md),
        if (progress != null && type != null) ...[
          CustomTabBar(
            initialIndex: _period.index,
            tabs: [
              TabItem(label: 'Semana', onTap: () => setState(() => _period = ProgressPeriod.week)),
              TabItem(label: 'Mes', onTap: () => setState(() => _period = ProgressPeriod.month)),
            ],
          ),
          if (types.length > 1) ...[
            SizedBox(height: context.spacing.sm),
            CustomTabBar(
              initialIndex: _type,
              tabs: [
                for (var i = 0; i < types.length; i++)
                  TabItem(label: activityTypeLabel(types[i]), onTap: () => setState(() => _type = i)),
              ],
            ),
          ],
          SizedBox(height: context.spacing.md),
          GroupProgressCard(
            progress: progress,
            members: widget.members,
            type: type,
            period: _period,
          ),
          SizedBox(height: context.spacing.md),
        ],
        ActivitySectionCard(
          title: 'Integrantes (${widget.members.length})',
          // Material propio: los ListTile pintan su toque sobre él.
          child: Material(
            type: MaterialType.transparency,
            child: MembersList(
              ranking: rankMembers(widget.members, type ?? ActivityGroupType.walk, _period),
            ),
          ),
        ),
        SizedBox(height: context.spacing.md),
      ],
    );
  }
}
