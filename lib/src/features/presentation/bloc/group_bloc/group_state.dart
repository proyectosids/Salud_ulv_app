

import 'package:salud_ulv_app/src/core/models/group.dart';

// UC-401 (cambios): GroupLoaded lleva los dos grupos; lista de grupos de
// actividad; GroupError conserva el código de la API.

abstract class GroupState {}

class GroupInitial extends GroupState {}
class GroupLoading extends GroupState {}

class GroupMember extends GroupState {}
class GroupNotMember extends GroupState {}


class ListGroupLoaded extends GroupState{
  final List<IGroup> departments;

  ListGroupLoaded(this.departments);
}


class GroupLoaded extends GroupState {
  final MyGroups groups;

  GroupLoaded(this.groups);
}


class ActivityGroupsLoaded extends GroupState {
  final List<ActivityGroup> activityGroups;

  ActivityGroupsLoaded(this.activityGroups);
}


class GroupError extends GroupState {
  final String message;
  final String? code;

  GroupError(this.message, {this.code});
}
