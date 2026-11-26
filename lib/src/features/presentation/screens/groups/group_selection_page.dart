import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/group_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/group/get_groups_list.dart';
import 'package:salud_ulv_app/src/core/usecase/group/join_group_use_case.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/group_bloc/group_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/group_bloc/group_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/group_bloc/group_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/groups/group_dependencies.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/group_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/group_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';

// UC-401 (archivo nuevo): pasos 2 a 5 del caso de uso. La persona recorre el
// árbol de su ocupación (empleado: vicerrectoría > departamento; estudiante:
// facultad > escuela), toca un grupo del nivel más bajo y confirma.
// Al cerrarse devuelve el nombre del grupo al que se unió, o null.
class GroupSelectionPage extends StatelessWidget {
  const GroupSelectionPage({super.key, required this.dependencies});

  final GroupDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => GetGroupsListBLoc(
            getGroupsList: GetGroupsListUseCase(
              dependencies.groups,
              dependencies.session,
              dependencies.members,
            ),
          )..add(LoadGroupsListEvent()),
        ),
        BlocProvider(
          create: (context) => JoinGroupBloc(
            joinGroupUseCase: JoinGroupUseCase(
              dependencies.groups,
              dependencies.members,
              dependencies.session,
            ),
          ),
        ),
      ],
      child: const _GroupSelectionView(),
    );
  }
}

class _GroupSelectionView extends StatefulWidget {
  const _GroupSelectionView();

  @override
  State<_GroupSelectionView> createState() => _GroupSelectionViewState();
}

class _GroupSelectionViewState extends State<_GroupSelectionView> {
  // Grupos superiores por los que se ha entrado (para volver atrás).
  final List<IGroup> _trail = [];
  String _joiningName = '';

  List<IGroup> _childrenOf(List<IGroup> groups, int? parentID) =>
      groups.where((group) => group.parentGroupID == parentID).toList();

  // Primer nivel. Si la única raíz solo agrupa (la Rectoría), se muestran
  // directamente sus hijos (las vicerrectorías).
  List<IGroup> _topLevel(List<IGroup> groups) {
    var level = _childrenOf(groups, null);
    while (level.length == 1 && !(level.first.isJoinable ?? false)) {
      final children = _childrenOf(groups, level.first.groupID);
      if (children.isEmpty) break;
      level = children;
    }
    return level;
  }

  void _open(List<IGroup> groups, IGroup group) {
    if (group.isJoinable ?? false) {
      _confirmJoin(group);
    } else if (_childrenOf(groups, group.groupID).isNotEmpty) {
      setState(() => _trail.add(group));
    } else {
      CustomSnackBar.show(
        context,
        message: 'Este grupo todavía no admite integrantes.',
      );
    }
  }

  void _confirmJoin(IGroup group) {
    final name = group.name ?? '';
    final joinBloc = context.read<JoinGroupBloc>();

    confirmGroupAction(
      context,
      title: 'Confirmar registro',
      message:
          'Te vas a registrar en «$name».\n\nDespués no podrás cambiar de grupo desde la app.',
      okLabel: 'Unirme',
      onConfirm: () {
        _joiningName = name;
        joinBloc.add(JoinGroupEvent(group.groupID!));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // "Atrás" sube un nivel antes de salir de la pantalla.
      canPop: _trail.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _trail.isNotEmpty) setState(_trail.removeLast);
      },
      child: Scaffold(
        backgroundColor: context.colors.background,
        appBar: AppBar(
          centerTitle: true,
          backgroundColor: context.colors.surface,
          title: CustomTextWidget(
            label: 'Grupos ULV',
            fontSize: context.fontsSize.title,
            fontWeight: .w700,
          ),
        ),
        body: SafeArea(
          child: BlocListener<JoinGroupBloc, GroupState>(
            listener: (context, state) {
              if (state is GroupMember) {
                Navigator.pop(context, _joiningName);
              } else if (state is GroupError) {
                CustomSnackBar.showError(context, state.message);
                // Ya tenía grupo: se vuelve para mostrar cuál es.
                if (state.code == GroupRequestException.alreadyInGroup) {
                  Navigator.pop(context);
                }
              }
            },
            child: BlocBuilder<GetGroupsListBLoc, GroupState>(
              builder: (context, state) {
                if (state is GroupError) {
                  return GroupErrorView(
                    message: state.message,
                    onRetry: () => context.read<GetGroupsListBLoc>().add(
                      LoadGroupsListEvent(),
                    ),
                  );
                }
                if (state is ListGroupLoaded) {
                  return _buildLevel(state.departments);
                }
                return const Center(child: CircularProgressIndicator());
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLevel(List<IGroup> groups) {
    final level = _trail.isEmpty
        ? _topLevel(groups)
        : _childrenOf(groups, _trail.last.groupID);

    if (level.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(context.spacing.lg),
          child: CustomTextWidget(
            label: 'Todavía no hay grupos disponibles para tu ocupación.',
            fontSize: context.fontsSize.body,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final joining = context.watch<JoinGroupBloc>().state is GroupLoading;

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
                  label: groupLevelTitle(level),
                  fontSize: context.fontsSize.title,
                  fontWeight: .w700,
                ),
                if (_trail.isNotEmpty)
                  CustomTextWidget(
                    label: _trail.map((group) => group.name).join(' · '),
                    fontSize: context.fontsSize.caption,
                    color: context.colors.textSecondary,
                  ),
                SizedBox(height: context.spacing.md),
                for (final group in level)
                  GroupOptionTile(
                    key: ValueKey(group.groupID),
                    leading: Icon(
                      (group.isJoinable ?? false)
                          ? Icons.groups_outlined
                          : Icons.account_tree_outlined,
                      color: context.colors.textPrimary,
                    ),
                    title: group.name ?? '',
                    subtitle: group.levelName,
                    trailing: (group.isJoinable ?? false)
                        ? Icons.add_circle_outline
                        : Icons.chevron_right,
                    onTap: () => _open(groups, group),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
