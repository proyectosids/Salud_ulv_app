// ACTIVIDAD RECIENTE DEL HOME (archivo nuevo)
//
// Reúne la última actividad guardada de cada ejercicio (un repositorio por
// ejercicio) y las ordena de la más reciente a la más antigua. Los ejercicios
// sin registros no aparecen.

import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/excercise_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';

class GetRecentActivitiesUseCase implements IGetRecentActivitiesUseCase {
  const GetRecentActivitiesUseCase(this.repos, this.currentUserSession);

  final List<IExerciseLocalRepo> repos;
  final ICurrentUserSession currentUserSession;

  @override
  Future<List<IPhysicalActivity>> execute() async {
    final userUUID = await currentUserSession.getCurrentUserUUID();
    if (userUUID == null) return const [];

    final recent = await Future.wait(
      repos.map((repo) => repo.getRecent(userUUID)),
    );

    final never = DateTime.fromMillisecondsSinceEpoch(0);
    return recent.whereType<IPhysicalActivity>().toList()..sort(
      (a, b) => (b.registeredAt ?? never).compareTo(a.registeredAt ?? never),
    );
  }
}
