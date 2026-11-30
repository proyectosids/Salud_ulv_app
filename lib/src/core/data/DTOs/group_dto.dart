import 'package:salud_ulv_app/src/core/models/group.dart';

// UC-401 (cambios): se leen el árbol (padre, nivel, si admite integrantes), la
// ruta, la semana y los integrantes con su actividad. Nuevos DTO de los grupos
// de actividad y de "mis grupos". (Antes los integrantes eran UserDTO.)
// UC-402 / UC-403 (rediseño): se leen el año y la imagen de cada grupo.

class GroupDTO {
  final int? groupID;
  final int? parentGroupID;
  final String? name;
  final String? description;
  // final String? building;
  final String? levelName;
  final bool isJoinable;
  final List<String> path;
  final GroupProgress? progress;
  final List<GroupParticipant> members;
  final GroupImageRef? image;

  GroupDTO({
    required this.groupID,
    required this.name,
    required this.description,
    // required this.building,
    required this.members,
    this.parentGroupID,
    this.levelName,
    this.isJoinable = false,
    this.path = const [],
    this.progress,
    this.image,
  });

  // ─── JSON → DTO ──────────────────────────────────
  factory GroupDTO.fromJson(Map<String, dynamic> json) {
    return GroupDTO(
      groupID: (json['groupID'] as num?)?.toInt(),
      parentGroupID: (json['parentGroupID'] as num?)?.toInt(),
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      // building: json['building'] ?? '',
      levelName: json['levelName'] ?? '',
      isJoinable: json['isJoinable'] == true,
      path: (json['path'] as List<dynamic>? ?? []).cast<String>(),
      progress: progressFromJson(json),
      members: membersFromJson(json['members']),
      image: imageFromJson(json['image'], GroupImageKind.ulv),
    );
  }

  /// La versión se usa como nombre de archivo: solo letras hexadecimales.
  static GroupImageRef? imageFromJson(Object? json, GroupImageKind kind) {
    if (json is! Map<String, dynamic>) return null;
    final id = (json['id'] as num?)?.toInt();
    final version = json['version'];
    if (id == null || version is! String) return null;
    if (!RegExp(r'^[0-9a-f]{16}$').hasMatch(version)) return null;
    return GroupImageRef(kind: kind, id: id, version: version);
  }

  // ─── DTO → Domain ─────────────────────────────────
  Group toDomain() {
    return Group(
      groupID: groupID,
      parentGroupID: parentGroupID,
      name: name,
      description: description,
      // building: building,
      levelName: levelName,
      isJoinable: isJoinable,
      path: path,
      progress: progress,
      members: members,
      image: image,
    );
  }

  static const _types = {
    'walk': ActivityGroupType.walk,
    'running': ActivityGroupType.running,
    'cycling': ActivityGroupType.cycling,
  };

  static ActivityWeek? rangeFromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final start = DateTime.tryParse('${json['start']}');
    final end = DateTime.tryParse('${json['end']}');
    if (start == null || end == null) return null;
    return ActivityWeek(start: start, end: end);
  }

  static MemberActivity? figuresFromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    return MemberActivity(
      steps: (json['steps'] as num?)?.toInt(),
      distanceMeters: (json['distance'] as num?)?.toDouble() ?? 0,
    );
  }

  static Effort _effortFromJson(Object? json) {
    if (json is! Map<String, dynamic>) return const Effort();
    return Effort(
      duration: Duration(milliseconds: (json['durationMs'] as num?)?.toInt() ?? 0),
      calories: (json['calories'] as num?)?.toDouble() ?? 0,
    );
  }

  static EffortSummary _summaryFromJson(Object? json) {
    if (json is! Map<String, dynamic>) return const EffortSummary();
    return EffortSummary(
      group: _effortFromJson(json['group']),
      mine: _effortFromJson(json['mine']),
    );
  }

  static GroupProgress? progressFromJson(Map<String, dynamic> json) {
    final week = rangeFromJson(json['week']);
    final month = rangeFromJson(json['month']);
    if (week == null || month == null) return null;
    final series = json['series'] as Map<String, dynamic>? ?? {};
    final monthlySeries = json['monthlySeries'] as Map<String, dynamic>? ?? {};
    final effort = json['effort'] as Map<String, dynamic>? ?? {};
    return GroupProgress(
      effort: {
        for (final entry in effort.entries)
          if (_types[entry.key] != null && entry.value is Map)
            _types[entry.key]!: PeriodEffort(
              week: _summaryFromJson((entry.value as Map)['week']),
              month: _summaryFromJson((entry.value as Map)['month']),
              year: _summaryFromJson((entry.value as Map)['year']),
            ),
      },
      week: week,
      month: month,
      year: rangeFromJson(json['year']),
      monthlySeries: _seriesFromJson(monthlySeries),
      types: [
        for (final name in json['types'] as List<dynamic>? ?? [])
          if (_types[name] != null) _types[name]!,
      ],
      series: _seriesFromJson(series),
    );
  }

  static Map<ActivityGroupType, List<ProgressDay>> _seriesFromJson(
    Map<String, dynamic> series,
  ) => {
    for (final entry in series.entries)
      if (_types[entry.key] != null)
        _types[entry.key]!: [
          for (final day in (entry.value as List).cast<Map<String, dynamic>>())
            ProgressDay(
              date: DateTime.parse('${day['date']}'),
              steps: (day['steps'] as num?)?.toInt(),
              distanceMeters: (day['distance'] as num?)?.toDouble() ?? 0,
            ),
        ],
  };

  static List<GroupParticipant> membersFromJson(Object? json) {
    if (json is! List) return [];
    return json.cast<Map<String, dynamic>>().map((member) {
      final totals = member['totals'] as Map<String, dynamic>? ?? {};
      return GroupParticipant(
        firstname: member['firstname'] as String?,
        surname: member['surname'] as String?,
        lastname: member['lastname'] as String?,
        isMe: member['isMe'] == true,
        totals: {
          for (final entry in totals.entries)
            if (_types[entry.key] != null)
              _types[entry.key]!: PeriodTotals(
                week: figuresFromJson((entry.value as Map)['week']),
                month: figuresFromJson((entry.value as Map)['month']),
                year: figuresFromJson((entry.value as Map)['year']),
              ),
        },
      );
    }).toList();
  }

  // ─── DTO → JSON ──────────────────────────────────
  // Map<String, dynamic> toJson() {
  //   return {
  //     'groupID': groupID,
  //     'name': name,
  //     'description': description,
  //     'building': building,
  //     'members': members
  //         .map((user) => user.toJson())
  //         .toList(),
  //   };
  // }
}

class ActivityGroupDTO {
  const ActivityGroupDTO._();

  static ActivityGroup fromJson(Map<String, dynamic> json) {
    return ActivityGroup(
      activityGroupID: (json['activityGroupID'] as num).toInt(),
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      type: switch (json['activityType']) {
        'running' => ActivityGroupType.running,
        'cycling' => ActivityGroupType.cycling,
        _ => ActivityGroupType.walk,
      },
      progress: GroupDTO.progressFromJson(json),
      members: GroupDTO.membersFromJson(json['members']),
      image: GroupDTO.imageFromJson(json['image'], GroupImageKind.activity),
    );
  }
}

class MyGroupsDTO {
  const MyGroupsDTO._();

  static MyGroups fromJson(Map<String, dynamic> json) {
    final group = json['group'];
    final activityGroup = json['activityGroup'];
    return MyGroups(
      group: group is Map<String, dynamic>
          ? GroupDTO.fromJson(group).toDomain()
          : null,
      activityGroup: activityGroup is Map<String, dynamic>
          ? ActivityGroupDTO.fromJson(activityGroup)
          : null,
    );
  }
}
