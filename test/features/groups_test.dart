import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salud_ulv_app/src/core/data/source/network/group_controller.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/models/roles.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/group_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/groups/group_dependencies.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/groups/member_group_main_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/main_wrapper.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/group_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/main_nav_bar.dart';

// UC-401 · Grupos en la app: la conexión con la API, la pestaña "Grupos" (sin
// grupo, elegir, confirmar, ver integrantes) y los grupos de actividad.

// ─── Dobles de prueba ─────────────────────────────────────────────────────

final _week = ActivityWeek(
  start: DateTime(2026, 11, 16),
  end: DateTime(2026, 11, 22),
);

// Rectoría > dos vicerrectorías > un departamento.
List<IGroup> _tree() => [
  Group(groupID: 1, name: 'Rectoría', levelName: 'Rectoría', isJoinable: false),
  Group(groupID: 2, parentGroupID: 1, name: 'Vicerrectoría Académica', levelName: 'Vicerrectoría', isJoinable: false),
  Group(groupID: 3, parentGroupID: 1, name: 'Vicerrectoría Estudiantil', levelName: 'Vicerrectoría', isJoinable: false),
  Group(groupID: 4, parentGroupID: 2, name: 'Dirección Campus Virtual', levelName: 'Departamento', isJoinable: true),
];

GroupProgress _progress(ActivityGroupType type) => GroupProgress(
  week: _week,
  month: ActivityWeek(start: DateTime(2026, 11, 1), end: DateTime(2026, 11, 30)),
  types: [type],
);

final _running = ActivityGroup(
  activityGroupID: 1,
  name: 'Running',
  description: 'Para quienes salen a correr.',
  type: ActivityGroupType.running,
  progress: _progress(ActivityGroupType.running),
  members: [
    GroupParticipant(
      firstname: 'Carla',
      surname: 'Prueba',
      totals: const {ActivityGroupType.running: PeriodTotals(week: MemberActivity(distanceMeters: 4200))},
    ),
  ],
);

class _FakeGroups implements IGroupRepo {
  MyGroups mine = const MyGroups();
  GroupRequestException? loadError;
  final joined = <int>[];
  final activityJoins = <int>[];
  int leaves = 0;

  @override
  Future<MyGroups> getMyGroups() async {
    if (loadError != null) throw loadError!;
    return mine;
  }

  /// null = el árbol de ejemplo.
  List<IGroup>? tree;

  @override
  Future<List<IGroup>?> getGroupsList(int typeID) async => tree ?? _tree();

  @override
  Future<void> joinGroup(String userUUID, int groupID) async {
    joined.add(groupID);
    mine = MyGroups(
      group: Group(
        groupID: groupID,
        name: 'Dirección Campus Virtual',
        path: ['Rectoría', 'Vicerrectoría Académica'],
        progress: _progress(ActivityGroupType.walk),
        members: [
          GroupParticipant(
            firstname: 'Ana',
            surname: 'Prueba',
            isMe: true,
            totals: const {ActivityGroupType.walk: PeriodTotals(week: MemberActivity(steps: 2100, distanceMeters: 4500))},
          ),
          GroupParticipant(firstname: 'Beto', surname: 'Prueba'),
        ],
      ),
    );
  }

  @override
  Future<List<ActivityGroup>> getActivityGroups() async => [
    _running,
    const ActivityGroup(activityGroupID: 2, name: 'Caminata', description: '', type: ActivityGroupType.walk),
  ];

  @override
  Future<void> joinActivityGroup(int activityGroupID) async {
    activityJoins.add(activityGroupID);
    mine = MyGroups(activityGroup: _running);
  }

  @override
  Future<void> leaveActivityGroup() async {
    leaves++;
    mine = const MyGroups();
  }
}

class _FakeSession implements ICurrentUserSession {
  @override
  Future<String?> getCurrentUserUUID() async => 'uuid-ana';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMembers implements IMemberLocalRepo {
  final saved = <int?>[];

  @override
  Future<int?> getMemberTypeID(String userUUID) async => 1;

  @override
  Future<void> setGroupID(String userUUID, int? groupID) async =>
      saved.add(groupID);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Token implements ITokenStorageRepo {
  @override
  Future<String?> getUserToken() async => 'token-de-prueba';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

GroupController _controller(MockClientHandler handler) => GroupController(
  client: MockClient(handler),
  tokenStorage: _Token(),
  apiUri: (path) => Uri.parse('http://api.test$path'),
);

// ─── Pruebas ──────────────────────────────────────────────────────────────

void main() {
  group('GroupController', () {
    test('lee mis dos grupos con integrantes, semana y actividad', () async {
      late http.Request sent;
      final controller = _controller((request) async {
        sent = request;
        return _json({
          'data': {
            'group': {
              'groupID': 4,
              'name': 'Dirección Campus Virtual',
              'path': ['Rectoría'],
              'week': {'start': '2026-11-16', 'end': '2026-11-22'},
              'month': {'start': '2026-11-01', 'end': '2026-11-30'},
              'types': ['walk'],
              'series': {'walk': [{'date': '2026-11-17', 'steps': 10, 'distance': 20.5}]},
              'members': [
                {'firstname': 'Ana', 'surname': 'Núñez', 'lastname': '', 'isMe': true, 'totals': {'walk': {'week': {'steps': 10, 'distance': 20.5}, 'month': null}}},
                {'firstname': 'Beto', 'surname': 'P', 'lastname': null, 'totals': {}},
              ],
            },
            'activityGroup': {
              'activityGroupID': 3,
              'name': 'Ciclismo',
              'activityType': 'cycling',
              'members': [],
            },
          },
        });
      });

      final mine = await controller.getMyGroups();

      expect(sent.url.path, '/groups/me');
      expect(sent.headers['authorization'], 'Bearer token-de-prueba');
      expect(mine.group!.path, ['Rectoría']);
      expect(mine.group!.progress!.week.start, DateTime(2026, 11, 16));
      expect(mine.group!.progress!.series[ActivityGroupType.walk]!.single.steps, 10);
      expect(mine.group!.members!.first.fullName, 'Ana Núñez');
      final ana = mine.group!.members!.first;
      expect(ana.isMe, isTrue);
      expect(ana.totals[ActivityGroupType.walk]!.week!.steps, 10);
      expect(ana.totals[ActivityGroupType.walk]!.week!.distanceMeters, 20.5);
      expect(mine.group!.members!.last.totals, isEmpty);
      expect(mine.activityGroup!.type, ActivityGroupType.cycling);
      expect(mine.activityGroup!.progress, isNull);
    });

    test('unirse envía solo el grupo y traduce el error de la API', () async {
      late http.Request sent;
      final controller = _controller((request) async {
        sent = request;
        return _json({'error': 'x', 'code': 'ALREADY_IN_GROUP'}, 409);
      });

      await expectLater(
        controller.joinGroup('uuid', 7),
        throwsA(
          isA<GroupRequestException>()
              .having((e) => e.code, 'code', 'ALREADY_IN_GROUP')
              .having((e) => e.message, 'message', 'Ya perteneces a un grupo.'),
        ),
      );
      expect(sent.url.path, '/groups/add');
      expect(jsonDecode(sent.body), {'groupID': 7});
    });

    test('salir del grupo de actividad es un DELETE sin Content-Type', () async {
      late http.Request sent;
      final controller = _controller((request) async {
        sent = request;
        return _json({'message': 'ok'});
      });

      await controller.leaveActivityGroup();

      expect(sent.method, 'DELETE');
      expect(sent.url.path, '/groups/activity');
      expect(sent.headers.keys.map((k) => k.toLowerCase()), isNot(contains('content-type')));
      expect(sent.headers['authorization'], 'Bearer token-de-prueba');
    });

    test('sin red lo dice con un mensaje claro', () async {
      final controller = _controller((_) async => throw http.ClientException('sin red'));

      await expectLater(
        controller.getActivityGroups(),
        throwsA(
          isA<GroupRequestException>().having(
            (e) => e.message,
            'message',
            contains('No se pudo conectar'),
          ),
        ),
      );
    });
  });

  group('textos', () {
    test('pasos con separador de miles y singular', () {
      expect(formatSteps(1), '1 paso');
      expect(formatSteps(950), '950 pasos');
      expect(formatSteps(12345), '12,345 pasos');
      expect(formatSteps(1234567), '1,234,567 pasos');
    });

    test('semana dentro de un mes y entre dos meses', () {
      expect(formatWeekRange(_week), 'Semana del 16 al 22 de noviembre');
      expect(
        formatWeekRange(
          ActivityWeek(start: DateTime(2026, 11, 30), end: DateTime(2026, 12, 6)),
        ),
        'Semana del 30 de noviembre al 6 de diciembre',
      );
    });

    test('el título del nivel usa su nombre salvo que se mezclen', () {
      expect(groupLevelTitle(_tree().sublist(1, 3)), 'Elige tu vicerrectoría');
      expect(groupLevelTitle(_tree()), 'Elige tu grupo');
    });
  });

  test('solo el miembro tiene la cuarta pestaña "Grupos"', () {
    List<String> labels(UserRole role) =>
        tabsForRole(role).whereType<RoleTab>().map((tab) => tab.label).toList();

    expect(labels(UserRole.member), ['Inicio', 'Actividades', 'Progreso', 'Grupos']);
    expect(labels(UserRole.guest), isNot(contains('Grupos')));
    expect(labels(UserRole.admin), isNot(contains('Grupos')));
  });

  group('pestaña Grupos', () {
    late _FakeGroups groups;
    late _FakeMembers members;

    setUp(() {
      groups = _FakeGroups();
      members = _FakeMembers();
    });

    Future<void> open(WidgetTester tester, {Size size = const Size(390, 844)}) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MemberGroupPage(
            dependencies: GroupDependencies(
              groups: groups,
              session: _FakeSession(),
              members: members,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    testWidgets('sin grupo, elige uno, confirma con su nombre y ve a su equipo', (tester) async {
      await open(tester);
      expect(find.text('¡Únete a un grupo y suma actividad física en equipo!'), findsOneWidget);

      await tap(tester, 'Unirme a mi grupo ULV');
      // La Rectoría (única raíz) se salta: se empieza en las vicerrectorías.
      expect(find.text('Elige tu vicerrectoría'), findsOneWidget);
      expect(find.text('Rectoría'), findsNothing);

      await tap(tester, 'Vicerrectoría Académica');
      expect(find.text('Elige tu departamento'), findsOneWidget);

      await tap(tester, 'Dirección Campus Virtual');
      expect(find.textContaining('«Dirección Campus Virtual»'), findsOneWidget);
      // El aviso se lee completo (sin "..."), aunque ocupe muchas líneas.
      final message = tester.renderObject<RenderParagraph>(
        find.textContaining('no podrás cambiar de grupo desde la app.'),
      );
      expect(message.didExceedMaxLines, isFalse);
      await tap(tester, 'Cancelar');
      expect(groups.joined, isEmpty);

      await tap(tester, 'Dirección Campus Virtual');
      await tap(tester, 'Unirme');

      expect(groups.joined, [4]);
      expect(members.saved, contains(4));
      expect(find.text('Te uniste a Dirección Campus Virtual'), findsOneWidget);
      expect(find.text('Rectoría · Vicerrectoría Académica'), findsOneWidget);
      expect(find.text('Semana del 16 al 22 de noviembre'), findsOneWidget);
      // Ana tiene actividad: sube al podio; Beto queda en la lista sin lugar.
      expect(find.text('Ana (tú)'), findsOneWidget);
      expect(find.text('2,100 pasos'), findsOneWidget);
      expect(find.text('Beto Prueba'), findsOneWidget);
      // En caminata la lista muestra los pasos, que definen el orden.
      expect(find.text('Sin registros'), findsOneWidget);
    });

    testWidgets('un departamento con áreas se abre y permite unirse a él mismo', (tester) async {
      groups.tree = [
        ..._tree(),
        Group(groupID: 5, parentGroupID: 4, name: 'Soporte', levelName: 'Área', isJoinable: true),
      ];
      await open(tester);
      await tap(tester, 'Unirme a mi grupo ULV');
      await tap(tester, 'Vicerrectoría Académica');
      // La vicerrectoría solo agrupa: no ofrece unirse a ella.
      expect(find.textContaining('Unirme a Vicerrectoría'), findsNothing);

      await tap(tester, 'Dirección Campus Virtual');
      expect(find.text('Soporte'), findsOneWidget);
      await tap(tester, 'Unirme a Dirección Campus Virtual');
      await tap(tester, 'Unirme');

      expect(groups.joined, [4]);
    });

    testWidgets('"atrás" sube un nivel antes de salir de la selección', (tester) async {
      await open(tester);
      await tap(tester, 'Unirme a mi grupo ULV');
      await tap(tester, 'Vicerrectoría Académica');

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Elige tu vicerrectoría'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Unirme a grupo de actividad'), findsOneWidget);
    });

    testWidgets('si no cargan los grupos muestra el error y permite reintentar', (tester) async {
      groups.loadError = const GroupRequestException('Sin conexión de prueba');
      await open(tester);
      expect(find.text('No se pudieron cargar los grupos'), findsOneWidget);
      expect(find.text('Sin conexión de prueba'), findsOneWidget);

      groups.loadError = null;
      await tap(tester, 'Reintentar');
      expect(find.text('Unirme a mi grupo ULV'), findsOneWidget);
    });

    testWidgets('grupo de actividad: unirse con confirmación y salir', (tester) async {
      await open(tester);
      await tap(tester, 'Unirme a grupo de actividad');
      await tap(tester, 'Running');
      expect(find.textContaining('«Running»'), findsOneWidget);
      await tap(tester, 'Unirme');

      expect(groups.activityJoins, [1]);
      expect(find.text('Te uniste a Running'), findsOneWidget);
      // Queda en la sección de actividad, con las cifras de esa actividad.
      expect(find.text('Carla P.'), findsOneWidget);
      // En el lugar de Carla en el podio y como total del grupo en el resumen.
      expect(find.text('4.20 km'), findsNWidgets(2));
      expect(find.textContaining('pasos'), findsNothing);

      await tap(tester, 'Grupo ULV');
      expect(find.text('Unirme a mi grupo ULV'), findsOneWidget);
      await tap(tester, 'Actividad');

      // El aviso "Te uniste" tapa unos segundos el final de la pantalla.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      await tap(tester, 'Salir del grupo');
      await tap(tester, 'Salir');
      expect(groups.leaves, 1);
      expect(find.text('Saliste del grupo de actividad'), findsOneWidget);
    });

    Future<void> pull(WidgetTester tester) async {
      await tester.fling(find.byType(RefreshIndicator), const Offset(0, 500), 1200);
      await tester.pumpAndSettle();
    }

    testWidgets('jalar hacia abajo recarga y conserva la sección', (tester) async {
      groups.mine = MyGroups(activityGroup: _running);
      await open(tester);
      await tap(tester, 'Actividad');
      expect(find.text('Carla P.'), findsOneWidget);

      groups.mine = MyGroups(
        activityGroup: ActivityGroup(
          activityGroupID: 1,
          name: 'Running renovado',
          description: '',
          type: ActivityGroupType.running,
        ),
      );
      await pull(tester);
      expect(find.text('Running renovado'), findsOneWidget);

      // Si la recarga falla, lo que había se queda y se avisa.
      groups.loadError = const GroupRequestException('Sin conexión de prueba');
      await pull(tester);
      expect(find.text('Running renovado'), findsOneWidget);
      expect(find.text('Sin conexión de prueba'), findsOneWidget);
    });

    testWidgets('también se puede jalar sin grupo y con error', (tester) async {
      groups.loadError = const GroupRequestException('Sin conexión de prueba');
      await open(tester);

      groups.loadError = null;
      await pull(tester);
      expect(find.text('Unirme a mi grupo ULV'), findsOneWidget);

      groups.mine = MyGroups(activityGroup: _running);
      await pull(tester);
      expect(find.text('Actividad'), findsOneWidget);
    });

    testWidgets('no se desborda en un teléfono angosto', (tester) async {
      groups.mine = MyGroups(activityGroup: _running);
      await open(tester, size: const Size(320, 568));
      await tap(tester, 'Actividad');
      expect(tester.takeException(), isNull);
    });
  });
}
