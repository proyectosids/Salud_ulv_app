import 'package:salud_ulv_app/src/core/models/user.dart';

// UC-401 (cambios):
//  • El grupo de ULV guarda su lugar en el árbol (padre, nivel, si admite
//    integrantes, grupos superiores) y la semana de las cifras.
//  • Los integrantes pasan de User a GroupParticipant (con su actividad).
//  • Nuevos: ActivityGroup (Running, Caminata, Ciclismo) y MyGroups (los dos
//    grupos de la persona).

abstract class IGroup{
  int? groupID;
  int? parentGroupID;
  String? name;
  String? description;
  // String? building;
  String? levelName;
  bool? isJoinable;
  /// Nombres de los grupos superiores, de la raíz hacia abajo.
  List<String>? path;
  GroupProgress? progress;
  List<GroupParticipant>? members;

  IGroup({
    this.groupID,
    this.parentGroupID,
    this.name,
    this.description,
    // this.building,
    this.levelName,
    this.isJoinable,
    this.path,
    this.progress,
    this.members
  });
}


class Group implements IGroup{
  @override
  int? groupID;
  @override
  int? parentGroupID;
  @override
  String? name;
  @override
  String? description;
  // String? building;
  @override
  String? levelName;
  @override
  bool? isJoinable;
  @override
  List<String>? path;
  @override
  GroupProgress? progress;
  @override
  List<GroupParticipant>? members;

  Group({
    this.groupID,
    this.parentGroupID,
    this.name,
    this.description,
    // this.building,
    this.levelName,
    this.isJoinable,
    this.path,
    this.progress,
    this.members
  });
}

/// Cifras de un periodo.
class MemberActivity {
  const MemberActivity({this.steps, required this.distanceMeters});

  /// null: la actividad no cuenta pasos (running, ciclismo).
  final int? steps;
  final double distanceMeters;
}

/// UC-402: lo de un integrante en un tipo de actividad; null sin registros.
class PeriodTotals {
  const PeriodTotals({this.week, this.month});

  final MemberActivity? week;
  final MemberActivity? month;
}

/// Un compañero de grupo: solo nombre y sus totales.
class GroupParticipant extends User {
  GroupParticipant({
    super.firstname,
    super.surname,
    super.lastname,
    this.isMe = false,
    this.totals = const {},
  });

  /// Es la persona que está viendo la pantalla.
  final bool isMe;
  final Map<ActivityGroupType, PeriodTotals> totals;

  String get fullName => [firstname, surname, lastname]
      .whereType<String>()
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .join(' ');
}

/// Rango de fechas (la semana de lunes a domingo o el mes).
class ActivityWeek {
  const ActivityWeek({required this.start, required this.end});

  final DateTime start;
  final DateTime end;
}

/// Total del grupo en un día.
class ProgressDay {
  const ProgressDay({required this.date, this.steps, required this.distanceMeters});

  final DateTime date;
  final int? steps;
  final double distanceMeters;
}

/// Tiempo y calorías sumados en un periodo.
class Effort {
  const Effort({this.duration = Duration.zero, this.calories = 0});

  final Duration duration;
  final double calories;
}

/// Lo del grupo y lo de quien mira.
class EffortSummary {
  const EffortSummary({this.group = const Effort(), this.mine = const Effort()});

  final Effort group;
  final Effort mine;
}

class PeriodEffort {
  const PeriodEffort({this.week = const EffortSummary(), this.month = const EffortSummary()});

  final EffortSummary week;
  final EffortSummary month;
}

/// UC-402: semana y mes en curso, actividades que muestra el grupo y su total
/// por día.
class GroupProgress {
  const GroupProgress({
    required this.week,
    required this.month,
    required this.types,
    this.series = const {},
    this.effort = const {},
  });

  final ActivityWeek week;
  final ActivityWeek month;
  final List<ActivityGroupType> types;
  final Map<ActivityGroupType, List<ProgressDay>> series;

  /// Vacío si la API todavía no lo envía.
  final Map<ActivityGroupType, PeriodEffort> effort;
}

enum ActivityGroupType { walk, running, cycling }

class ActivityGroup {
  const ActivityGroup({
    required this.activityGroupID,
    required this.name,
    required this.description,
    required this.type,
    this.progress,
    this.members = const [],
  });

  final int activityGroupID;
  final String name;
  final String description;
  final ActivityGroupType type;
  final GroupProgress? progress;
  final List<GroupParticipant> members;
}

/// Los dos grupos de la persona; null en el que todavía no tiene.
class MyGroups {
  const MyGroups({this.group, this.activityGroup});

  final IGroup? group;
  final ActivityGroup? activityGroup;

  bool get isEmpty => group == null && activityGroup == null;
}
