


import 'package:salud_ulv_app/src/core/models/statistics.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/check_connection_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/statistics_usecase.dart';

class GetAnthroStatisticsAdmin implements IGetStatisticsUseCase {

  final IAnthropometricExtRepo anthropometricExtRepo;
  final ICheckConnectionRepo checkConnectionRepo;

  const GetAnthroStatisticsAdmin(this.anthropometricExtRepo, this.checkConnectionRepo);

  @override
  Future<CentralTendency?> getCentralTendency() {
    // TODO: implement getCentralTendency
    throw UnimplementedError();
  }

  @override
  Future<Dispersion?> getDispertion() {
    // TODO: implement getDispertion
    throw UnimplementedError();
  }

  @override
  Future<NormalityResult?> getNormality() {
    // TODO: implement getNormality
    throw UnimplementedError();
  }
}