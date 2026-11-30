import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/usecase/group/activity_group_use_cases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/group_bloc/group_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/group_bloc/group_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/group_bloc/group_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/groups/group_dependencies.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/group_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';
// CAMBIO (toques suaves de color).
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/soft_accents.dart';

// UC-401 (archivo nuevo): elegir (o cambiar) el grupo de actividad. Al cerrarse
// devuelve el nombre del grupo elegido, o null.
class ActivityGroupSelectionPage extends StatelessWidget {
  const ActivityGroupSelectionPage({
    super.key,
    required this.dependencies,
    this.currentGroup,
  });

  final GroupDependencies dependencies;

  /// El grupo de actividad actual, si ya tiene uno.
  final ActivityGroup? currentGroup;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => GetActivityGroupsBloc(
            getActivityGroups: GetActivityGroupsUseCase(dependencies.groups),
          )..add(LoadActivityGroupsEvent()),
        ),
        BlocProvider(
          create: (context) => ChangeActivityGroupBloc(
            joinActivityGroup: JoinActivityGroupUseCase(dependencies.groups),
            leaveActivityGroup: LeaveActivityGroupUseCase(dependencies.groups),
          ),
        ),
      ],
      child: _ActivityGroupSelectionView(currentGroup: currentGroup),
    );
  }
}

class _ActivityGroupSelectionView extends StatefulWidget {
  const _ActivityGroupSelectionView({required this.currentGroup});

  final ActivityGroup? currentGroup;

  @override
  State<_ActivityGroupSelectionView> createState() =>
      _ActivityGroupSelectionViewState();
}

class _ActivityGroupSelectionViewState
    extends State<_ActivityGroupSelectionView> {
  String _joiningName = '';

  void _confirmJoin(ActivityGroup group) {
    final current = widget.currentGroup;
    final changeBloc = context.read<ChangeActivityGroupBloc>();

    confirmGroupAction(
      context,
      title: 'Confirmar registro',
      message: current == null
          ? 'Te vas a registrar en «${group.name}».\n\nPodrás salir cuando quieras.'
          : 'Te vas a registrar en «${group.name}».\n\nSaldrás de «${current.name}».',
      okLabel: 'Unirme',
      onConfirm: () {
        _joiningName = group.name;
        changeBloc.add(JoinActivityGroupEvent(group.activityGroupID));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: context.colors.surface,
        // CAMBIO (toques suaves): línea de color bajo el título.
        shape: softAppBarLine(context),
        title: CustomTextWidget(
          label: 'Grupos de actividad',
          fontSize: context.fontsSize.title,
          fontWeight: .w700,
        ),
      ),
      body: SafeArea(
        child: BlocListener<ChangeActivityGroupBloc, GroupState>(
          listener: (context, state) {
            if (state is GroupMember) {
              Navigator.pop(context, _joiningName);
            } else if (state is GroupError) {
              CustomSnackBar.showError(context, state.message);
            }
          },
          child: BlocBuilder<GetActivityGroupsBloc, GroupState>(
            builder: (context, state) {
              if (state is GroupError) {
                return GroupErrorView(
                  message: state.message,
                  onRetry: () => context.read<GetActivityGroupsBloc>().add(
                    LoadActivityGroupsEvent(),
                  ),
                );
              }
              if (state is ActivityGroupsLoaded) {
                return _buildList(state.activityGroups);
              }
              return const Center(child: CircularProgressIndicator());
            },
          ),
        ),
      ),
    );
  }

  Widget _buildList(List<ActivityGroup> groups) {
    final joining =
        context.watch<ChangeActivityGroupBloc>().state is GroupLoading;

    return Column(
      children: [
        if (joining) const LinearProgressIndicator(),
        Expanded(
          child: AbsorbPointer(
            absorbing: joining,
            child: ListView(
              padding: EdgeInsets.all(context.spacing.md),
              children: [
                CustomTextWidget(
                  label: groups.isEmpty
                      ? 'Todavía no hay grupos de actividad.'
                      : 'Elige tu actividad',
                  fontSize: context.fontsSize.title,
                  fontWeight: .w700,
                  color: context.colors.softTitle,
                ),
                SizedBox(height: context.spacing.md),
                for (final group in groups) _buildOption(group),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOption(ActivityGroup group) {
    final isCurrent =
        widget.currentGroup?.activityGroupID == group.activityGroupID;

    return GroupOptionTile(
      key: ValueKey(group.activityGroupID),
      leading: FaIcon(
        activityGroupIcon(group.type),
        color: context.colors.onSoftFill,
      ),
      title: group.name,
      subtitle: isCurrent ? 'Tu grupo actual' : group.description,
      trailing: isCurrent ? Icons.check_circle : Icons.add_circle_outline,
      onTap: isCurrent ? null : () => _confirmJoin(group),
    );
  }
}
