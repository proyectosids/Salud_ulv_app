

import 'package:salud_ulv_app/src/core/models/statistics.dart';

abstract class IGetStatisticsUseCase{
  Future<CentralTendency?> getCentralTendency();
  Future<Dispersion?> getDispertion();
  Future<NormalityResult?> getNormality();
}