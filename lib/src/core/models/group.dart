import 'package:salud_ulv_app/src/core/models/user.dart';

// UC-401 (cambios):
//  • El grupo de ULV guarda su lugar en el árbol (padre, nivel, si admite
//    integrantes, grupos superiores) y la semana de las cifras.
//  • Los integrantes pasan de User a GroupParticipant (con su actividad).
//  • Nuevos: ActivityGroup (Running, Caminata, Ciclismo) y MyGroups (los dos
//    grupos de la persona).
// UC-402 / UC-403 (rediseño): periodo año (totales, esfuerzo y total por mes) y
// la imagen que le toca a cada grupo.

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
  /// null: no le toca ninguna imagen.
  GroupImageRef? image;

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
    this.members,
    this.image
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
  @override
  GroupImageRef? image;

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
    this.members,
    this.image
  });
}

/// "ulv" = grupo del organigrama · "activity" = grupo de actividad.
enum GroupImageKind { ulv, activity }

/// UC-403: de qué grupo viene la imagen (puede ser un superior) y su versión.
class GroupImageRef {
  const GroupImageRef({required this.kind, required this.id, required this.version});

  final GroupImageKind kind;
  final int id;

  /// Cambia cuando cambia la imagen.
  final String version;

  @override
  bool operator ==(Object other) =>
      other is GroupImageRef &&
      other.kind == kind &&
      other.id == id &&
      other.version == version;

  @override
  int get hashCode => Object.hash(kind, id, version);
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
  const PeriodTotals({this.week, this.month, this.year});

  final MemberActivity? week;
  final MemberActivity? month;
  final MemberActivity? year;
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
  const PeriodEffort({
    this.week = const EffortSummary(),
    this.month = const EffortSummary(),
    this.year = const EffortSummary(),
  });

  final EffortSummary week;
  final EffortSummary month;
  final EffortSummary year;
}

/// UC-402: semana, mes y año en curso, actividades que muestra el grupo y su
/// total por día (y por mes para el año).
class GroupProgress {
  const GroupProgress({
    required this.week,
    required this.month,
    required this.types,
    this.series = const {},
    this.effort = const {},
    this.year,
    this.monthlySeries = const {},
  });

  final ActivityWeek week;
  final ActivityWeek month;

  /// null si la API todavía no lo envía: no se ofrece el año.
  final ActivityWeek? year;
  final List<ActivityGroupType> types;
  /// Total por mes del año; la fecha es el día 1 de cada mes.
  final Map<ActivityGroupType, List<ProgressDay>> monthlySeries;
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
    this.image,
  });

  final int activityGroupID;
  final String name;
  final String description;
  final ActivityGroupType type;
  final GroupProgress? progress;
  final List<GroupParticipant> members;
  final GroupImageRef? image;
}

/// Los dos grupos de la persona; null en el que todavía no tiene.
class MyGroups {
  const MyGroups({this.group, this.activityGroup});

  final IGroup? group;
  final ActivityGroup? activityGroup;

  bool get isEmpty => group == null && activityGroup == null;
}
