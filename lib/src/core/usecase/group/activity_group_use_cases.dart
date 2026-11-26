import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/group_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/group_usecases.dart';

// UC-401 (archivo nuevo): grupos de actividad (Running, Caminata, Ciclismo).
// Son voluntarios y solo existen en el servidor.

class GetActivityGroupsUseCase implements IGetActivityGroupsUseCase {
  final IGroupRepo groupRepo;

  const GetActivityGroupsUseCase(this.groupRepo);

  @override
  Future<List<ActivityGroup>> execute() => groupRepo.getActivityGroups();
}

class JoinActivityGroupUseCase implements IJoinActivityGroupUseCase {
  final IGroupRepo groupRepo;

  const JoinActivityGroupUseCase(this.groupRepo);

  @override
  Future<void> execute(int activityGroupID) =>
      groupRepo.joinActivityGroup(activityGroupID);
}

class LeaveActivityGroupUseCase implements ILeaveActivityGroupUseCase {
  final IGroupRepo groupRepo;

  const LeaveActivityGroupUseCase(this.groupRepo);

  @override
  Future<void> execute() => groupRepo.leaveActivityGroup();
}
