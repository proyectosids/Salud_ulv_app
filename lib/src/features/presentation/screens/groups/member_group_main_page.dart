import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/usecase/group/activity_group_use_cases.dart';
import 'package:salud_ulv_app/src/core/usecase/group/get_member_group.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/group_bloc/group_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/group_bloc/group_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/group_bloc/group_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/groups/activity_group_selection_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/groups/empty_group_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/groups/group_dependencies.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/groups/group_selection_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/group_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/tabs_menu.dart';
// CAMBIO (toques suaves de color).
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/soft_accents.dart';

// UC-401 (cambios): pantalla de la pestaña "Grupos".
//  • Pide a la API los dos grupos de la persona (antes dependía del groupID del
//    teléfono y la vista de "mi grupo" nunca se cargaba).
//  • Sin ningún grupo muestra EmptyGroupPage; con alguno, dos secciones:
//    "Grupo ULV" y "Actividad", con sus integrantes.
//  • Unirse se hace en GroupSelectionPage / ActivityGroupSelectionPage (antes
//    la lista no se podía tocar) y se confirma con un mensaje.
// CAMBIO (rediseño):
//  • Las secciones se cambian arriba con TabbedContainer (tabs_menu.dart).
//  • Jalar hacia abajo recarga la pantalla sin perder la sección ni el periodo.
// CAMBIO (portada y podio): cada grupo recibe su imagen, y el final de la lista
// deja libre el espacio que tapa la barra de navegación flotante.
class MemberGroupPage extends StatelessWidget {
  const MemberGroupPage({super.key, this.dependencies});

  /// Solo para pruebas; por omisión se usan los de la app.
  final GroupDependencies? dependencies;

  @override
  Widget build(BuildContext context) {
    final dependencies = this.dependencies ?? GroupDependencies();

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => GetMemberGroupBLoc(
            getMemberGroupUseCase: GetMemberGroupUseCase(
              dependencies.session,
              dependencies.groups,
              dependencies.members,
            ),
          )..add(LoadMemberGroupEvent()),
        ),
        BlocProvider(
          create: (context) => ChangeActivityGroupBloc(
            joinActivityGroup: JoinActivityGroupUseCase(dependencies.groups),
            leaveActivityGroup: LeaveActivityGroupUseCase(dependencies.groups),
          ),
        ),
      ],
      child: _MemberGroupPage(dependencies: dependencies),
    );
  }
}

class _MemberGroupPage extends StatefulWidget {
  const _MemberGroupPage({required this.dependencies});

  final GroupDependencies dependencies;

  @override
  State<_MemberGroupPage> createState() => _MemberGroupPageState();
}

class _MemberGroupPageState extends State<_MemberGroupPage> {
  // 0 = grupo ULV, 1 = grupo de actividad.
  int _section = 0;

  void _reload() =>
      context.read<GetMemberGroupBLoc>().add(LoadMemberGroupEvent());

  Future<void> _refresh() async {
    final event = RefreshMemberGroupEvent();
    context.read<GetMemberGroupBLoc>().add(event);
    final error = await event.done.future;
    // Sin datos en pantalla, el error ya se ve completo en GroupErrorView.
    if (!mounted || error == null) return;
    if (context.read<GetMemberGroupBLoc>().state is GroupLoaded) {
      CustomSnackBar.showError(context, error);
    }
  }

  // Abre una pantalla de selección; al volver recarga y, si se unió, lo avisa.
  Future<void> _openSelection(Widget page, int section) async {
    final joined = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (context) => page),
    );
    if (!mounted) return;
    if (joined != null) {
      setState(() => _section = section);
      CustomSnackBar.showSuccess(context, 'Te uniste a $joined');
    }
    _reload();
  }

  void _chooseGroup() => _openSelection(
    GroupSelectionPage(dependencies: widget.dependencies),
    0,
  );

  void _chooseActivityGroup([ActivityGroup? current]) => _openSelection(
    ActivityGroupSelectionPage(
      dependencies: widget.dependencies,
      currentGroup: current,
    ),
    1,
  );

  void _confirmLeave(ActivityGroup group) {
    final changeBloc = context.read<ChangeActivityGroupBloc>();
    confirmGroupAction(
      context,
      title: 'Salir del grupo',
      message: '¿Quieres salir de «${group.name}»?',
      okLabel: 'Salir',
      onConfirm: () => changeBloc.add(LeaveActivityGroupEvent()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        centerTitle: true,
        automaticallyImplyLeading: false,
        backgroundColor: context.colors.surface,
        // CAMBIO (toques suaves): línea de color bajo el título.
        shape: softAppBarLine(context),
        title: CustomTextWidget(
          label: 'Grupos',
          fontSize: context.fontsSize.headline,
          fontWeight: .w700,
        ),
      ),
      body: BlocListener<ChangeActivityGroupBloc, GroupState>(
        listener: (context, state) {
          if (state is GroupNotMember) {
            CustomSnackBar.showSuccess(
              context,
              'Saliste del grupo de actividad',
            );
            _reload();
          } else if (state is GroupError) {
            CustomSnackBar.showError(context, state.message);
          }
        },
        child: RefreshIndicator(
          onRefresh: _refresh,
          color: context.colors.tertiary,
          backgroundColor: context.colors.surface,
          child: BlocBuilder<GetMemberGroupBLoc, GroupState>(
            builder: (context, state) {
              if (state is GroupError) {
                return GroupErrorView(message: state.message, onRetry: _reload);
              }
              if (state is GroupLoaded) return _buildGroups(state.groups);
              return const Center(child: CircularProgressIndicator());
            },
          ),
        ),
      ),
    );
  }

  Widget _buildGroups(MyGroups groups) {
    if (groups.isEmpty) {
      return EmptyGroupPage(
        onJoinGroup: _chooseGroup,
        onJoinActivityGroup: _chooseActivityGroup,
      );
    }

    Widget section(List<Widget> children) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(context.spacing.xs).add(
        EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      ),
      children: [
        TabbedContainer(
          initialIndex: _section,
          onChanged: (index) => _section = index,
          pages: [
            TabPage(
              title: 'Grupo ULV',
              icon: Icons.school_outlined,
              child: section(_buildGroupSection(groups.group)),
            ),
            TabPage(
              title: 'Actividad',
              icon: Icons.directions_run,
              child: section(_buildActivitySection(groups.activityGroup)),
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _buildGroupSection(IGroup? group) {
    if (group == null) {
      return _buildJoinPrompt(
        message:
            'Aún no estás en tu grupo ULV. Regístrate en tu área de trabajo o en tu escuela.',
        buttonLabel: 'Unirme a mi grupo ULV',
        onPressed: _chooseGroup,
      );
    }

    return [
      GroupRoster(
        key: const ValueKey('ulv'),
        title: group.name ?? '',
        subtitle: (group.path ?? []).join(' · '),
        progress: group.progress,
        members: group.members ?? [],
        image: group.image,
        images: widget.dependencies.images,
      ),
    ];
  }

  List<Widget> _buildActivitySection(ActivityGroup? group) {
    if (group == null) {
      return _buildJoinPrompt(
        message:
            'Aún no estás en un grupo de actividad. Elige correr, caminar o pedalear en equipo.',
        buttonLabel: 'Elegir grupo de actividad',
        onPressed: _chooseActivityGroup,
      );
    }

    return [
      GroupRoster(
        key: ValueKey(group.activityGroupID),
        title: group.name,
        subtitle: group.description,
        progress: group.progress,
        members: group.members,
        image: group.image,
        images: widget.dependencies.images,
      ),
      BlocBuilder<ChangeActivityGroupBloc, GroupState>(
        builder: (context, state) {
          if (state is GroupLoading) return const LinearProgressIndicator();
          return Row(
            children: [
              Expanded(
                child: SimpleButton(
                  label: 'Cambiar',
                  fullWidth: true,
                  color: context.colors.surface,
                  textColor: context.colors.textPrimary,
                  onPressed: () => _chooseActivityGroup(group),
                ),
              ),
              SizedBox(width: context.spacing.sm),
              Expanded(
                child: SimpleButton(
                  label: 'Salir del grupo',
                  fullWidth: true,
                  color: context.colors.surface,
                  textColor: context.colors.danger,
                  onPressed: () => _confirmLeave(group),
                ),
              ),
            ],
          );
        },
      ),
    ];
  }

  List<Widget> _buildJoinPrompt({
    required String message,
    required String buttonLabel,
    required VoidCallback onPressed,
  }) {
    return [
      SizedBox(height: context.spacing.lg),
      // CAMBIO (toques suaves): icono dentro de un círculo pastel.
      Center(
        child: Container(
          padding: EdgeInsets.all(context.spacing.md),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: context.colors.softFill,
          ),
          child: FaIcon(
            FontAwesomeIcons.peopleGroup,
            size: context.spacing.xxl,
            color: context.colors.onSoftFill,
          ),
        ),
      ),
      SizedBox(height: context.spacing.md),
      CustomTextWidget(
        label: message,
        fontSize: context.fontsSize.body,
        textAlign: TextAlign.center,
      ),
      SizedBox(height: context.spacing.lg),
      SimpleButton(
        label: buttonLabel,
        sameColorAsBorder: true,
        fontWeight: .w700,
        color: context.colors.tertiary,
        textColor: context.colors.textAlt,
        fullWidth: true,
        onPressed: onPressed,
      ),
    ];
  }
}
