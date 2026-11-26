
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/group_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/group_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/group_bloc/group_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/group_bloc/group_state.dart';

// UC-401 (cambios): los errores muestran un mensaje en español; "mi grupo"
// entrega los dos grupos; nuevos blocs de los grupos de actividad.

/// Mensaje que se puede mostrar de cualquier fallo.
GroupError _toError(Object error) {
  debugPrint(error.toString());
  final failure = GroupRequestException.from(error);
  return GroupError(failure.message, code: failure.code);
}


class GetGroupsListBLoc extends Bloc<GroupEvent, GroupState>{
  final IGetGroupListUseCase getGroupsList;

  GetGroupsListBLoc({required this.getGroupsList}) : super(GroupInitial()) {
    on<LoadGroupsListEvent>((event, emit) async {
      try {
        emit(GroupLoading());
        final groupsList = await getGroupsList.execute();
        // debugPrint(departments.toString());
        emit(ListGroupLoaded(groupsList ?? []));
      } catch (e) {
        emit(_toError(e));
      }
    });
  }
}



class JoinGroupBloc extends Bloc<GroupEvent, GroupState>{
  final IJoinGroupUseCase joinGroupUseCase;

  JoinGroupBloc({required this.joinGroupUseCase}) : super(GroupInitial()) {
    on<JoinGroupEvent>((event, emit) async {
      // Un segundo toque mientras se envía no repite la petición.
      if (state is GroupLoading) return;
      try {
        emit(GroupLoading());
        await joinGroupUseCase.execute(event.groupID);
        emit(GroupMember());
      } catch (e) {
        emit(_toError(e));
      }
    });
  }
}



class GetMemberGroupBLoc extends Bloc<GroupEvent, GroupState>{
  final IGetMemberGroupUseCase getMemberGroupUseCase;

  GetMemberGroupBLoc({required this.getMemberGroupUseCase}) : super(GroupInitial()) {
    on<LoadMemberGroupEvent>((event, emit) async {
      try {
        emit(GroupLoading());
        final groups = await getMemberGroupUseCase.execute();
        emit(GroupLoaded(groups));
      } catch (e) {
        emit(_toError(e));
      }
    });
    // CAMBIO: recarga sin pasar por GroupLoading; si falla y ya había datos,
    // se quedan en pantalla y solo se avisa.
    on<RefreshMemberGroupEvent>((event, emit) async {
      try {
        emit(GroupLoaded(await getMemberGroupUseCase.execute()));
        event.done.complete(null);
      } catch (e) {
        final error = _toError(e);
        if (state is! GroupLoaded) emit(error);
        event.done.complete(error.message);
      }
    });
  }
}


class CheckGroupMembershipBLoc extends Bloc<GroupEvent, GroupState>{
  final ICheckGroupMembershipUseCase checkGroupMembershipUseCase;

  CheckGroupMembershipBLoc({required this.checkGroupMembershipUseCase}) : super(GroupInitial()) {
    on<CheckGroupMembershipEvent>((event, emit) async {
      try {
        emit(GroupLoading());
        final hasGroup = await checkGroupMembershipUseCase.execute();

        if(!hasGroup) {
          emit(GroupNotMember());
        } else {
          emit(GroupMember());
        }
      } catch (e) {
        debugPrint(e.toString());
        emit(GroupError('Could not load group'));
      }
    });
  }
}


class GetActivityGroupsBloc extends Bloc<GroupEvent, GroupState>{
  final IGetActivityGroupsUseCase getActivityGroups;

  GetActivityGroupsBloc({required this.getActivityGroups}) : super(GroupInitial()) {
    on<LoadActivityGroupsEvent>((event, emit) async {
      try {
        emit(GroupLoading());
        emit(ActivityGroupsLoaded(await getActivityGroups.execute()));
      } catch (e) {
        emit(_toError(e));
      }
    });
  }
}


/// Unirse, cambiar (JoinActivityGroupEvent) o salir (LeaveActivityGroupEvent).
class ChangeActivityGroupBloc extends Bloc<GroupEvent, GroupState>{
  final IJoinActivityGroupUseCase joinActivityGroup;
  final ILeaveActivityGroupUseCase leaveActivityGroup;

  ChangeActivityGroupBloc({
    required this.joinActivityGroup,
    required this.leaveActivityGroup,
  }) : super(GroupInitial()) {
    on<JoinActivityGroupEvent>((event, emit) async {
      if (state is GroupLoading) return;
      try {
        emit(GroupLoading());
        await joinActivityGroup.execute(event.activityGroupID);
        emit(GroupMember());
      } catch (e) {
        emit(_toError(e));
      }
    });
    on<LeaveActivityGroupEvent>((event, emit) async {
      if (state is GroupLoading) return;
      try {
        emit(GroupLoading());
        await leaveActivityGroup.execute();
        emit(GroupNotMember());
      } catch (e) {
        emit(_toError(e));
      }
    });
  }
}
