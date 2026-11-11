

import 'package:flutter/widgets.dart';
import 'package:salud_ulv_app/src/core/models/exercise_samples.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/excercise_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_sample_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';

class GetRecentSamplesUseCase implements IGetRecentSamplesUseCase{
  final IActivitySampleRepo activitySampleRepo;
  final IExerciseLocalRepo exerciseLocalRepo;
  final ICurrentUserSession currentUserSession;

  const GetRecentSamplesUseCase(this.activitySampleRepo, this.exerciseLocalRepo, this.currentUserSession);

  @override
  Future<List<IActivitySample>?> execute() async{

    final userUUID = await currentUserSession.getCurrentUserUUID();
    if(userUUID == null) return null;

    final recentID = await exerciseLocalRepo.getRecentID(userUUID);
    if(recentID == null) return null;

    final data = await activitySampleRepo.getSamples(recentID);
    if(data == null) return null;

    return data;

    
  }
}