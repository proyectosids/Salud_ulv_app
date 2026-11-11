import 'dart:math';

import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/anthropometric_usecase.dart';
import 'package:uuid/uuid.dart';

class SaveAnthroUsecase implements ISaveAnthroUseCase{
  final IAnthropometricLocalRepo anthropometricRepo;
  final ICurrentUserSession currentUserSession;

  const SaveAnthroUsecase(this.anthropometricRepo, this.currentUserSession);

  @override
  Future<void> saveBasics (Anthropometrics data) async {
    // data validation

    final ranges = basicAnthroRanges;

    if(!(data.height! >= ranges['Altura']!.min && data.height! <= ranges['Altura']!.max)){throw Exception("Altura fuera de los rangos establecidos");}

    if(!(data.weight! >= ranges['Peso']!.min && data.weight! <= ranges['Peso']!.max)){throw Exception("Peso fuera de los rangos establecidos");} //stndy

    data.bmi ??= (data.weight! / pow(data.height! * 100, 2));


    // Insertion of identifiers
    data.anthropometricID = Uuid().v4().toUpperCase();
    data.userID = await currentUserSession.getCurrentUserUUID();
    data.registeredAt = DateTime.now();
    

    await anthropometricRepo.saveBasics(data);
  }

  @override
  Future<void> saveAdvanced(Anthropometrics data) {
    // TODO: implement saveAdvanced
    throw UnimplementedError();
  }
}