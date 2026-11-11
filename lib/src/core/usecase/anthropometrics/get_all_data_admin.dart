import 'package:flutter/cupertino.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/check_connection_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/anthropometric_usecase.dart';

class GetAllAnthroAdmin implements IGetAllAnthroUseCase{
  final IAnthropometricExtRepo anthropometricRepo;
  final ICheckConnectionRepo checkConnectionRepo;
  // final ICurrentUserSession currentUserSession;

  const GetAllAnthroAdmin(this.anthropometricRepo, this.checkConnectionRepo);

  @override
  Future<List<Anthropometrics>?> execute() async{
    final hasConnection = await checkConnectionRepo.hasConnection();
    if(!hasConnection) throw Exception('No hay conexión a internet');

    final data = await anthropometricRepo.getAll();
    debugPrint(data.toString());
    if(data == null) return null;
    
    return data;
  }
}