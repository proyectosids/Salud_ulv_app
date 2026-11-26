import 'package:salud_ulv_app/src/core/data/source/local/sqflite/member_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/network/group_controller.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/group_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';

// UC-401 (archivo nuevo): de dónde sacan sus datos las pantallas de grupos. En
// la app son los de siempre; las pruebas pueden sustituirlos.
class GroupDependencies {
  GroupDependencies({
    IGroupRepo? groups,
    ICurrentUserSession? session,
    IMemberLocalRepo? members,
  }) : groups = groups ?? GroupController(),
       session = session ?? CurrentUserSession(),
       members = members ?? MemberLocalRepo();

  final IGroupRepo groups;
  final ICurrentUserSession session;
  final IMemberLocalRepo members;
}
