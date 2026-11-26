

import 'dart:async';

// UC-401 (cambios): eventos de los grupos de actividad.

abstract class GroupEvent {}

class LoadGroupsListEvent extends GroupEvent {}
class LoadMemberGroupEvent extends GroupEvent {}

/// Jalar para recargar: no borra la pantalla mientras llega la respuesta.
class RefreshMemberGroupEvent extends GroupEvent {
  /// Termina con el mensaje de error, o null si salió bien.
  final Completer<String?> done = Completer<String?>();
}

class CheckGroupMembershipEvent extends GroupEvent{}

class JoinGroupEvent extends GroupEvent {
  final int groupID;

  JoinGroupEvent(this.groupID);
}

class LoadActivityGroupsEvent extends GroupEvent {}

class JoinActivityGroupEvent extends GroupEvent {
  final int activityGroupID;

  JoinActivityGroupEvent(this.activityGroupID);
}

class LeaveActivityGroupEvent extends GroupEvent {}
