import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/anthropometric_usecase.dart';


class EvalAnthroUseCase implements ICheckAnthroUseCase {
  final IAnthropometricLocalRepo anthroRepo;
  final ICurrentUserSession currentUserSession;
  final IMemberLocalRepo memberLocalRepo;

  const EvalAnthroUseCase(
    this.anthroRepo,
    this.currentUserSession,
    this.memberLocalRepo,
  );

  @override
  Future<(Map<String, ({num max, num min})>?, Map<String, num>?)>
  execute(String anthropometricID) async {
    final userUUID = await currentUserSession.getCurrentUserUUID();
    if (userUUID == null) return (null, null);

    // Regla de negocio: sin sexo registrado se usan los rangos de hombre.
    final gender = await memberLocalRepo.getGender(userUUID);
    final metrics = (gender == 'male' || gender == null)
        ? AnthroMetrics.men
        : AnthroMetrics.women;

    final anthroData = await anthroRepo.getById(userUUID, anthropometricID);
    if (anthroData == null) return (null, null);

    // Mismo formato de salida que antes: la interfaz no cambia.
    final ranges = <String, ({num max, num min})>{
      for (final m in metrics.values) m.key: (min: m.min, max: m.max),
    };

    // CAMBIO (indicadores): sin datos avanzados se devuelven los rangos (el
    // indicador de IMC los necesita según el sexo), pero no las alertas.
    if(anthroData.smm == 0) return (ranges, null);

    final Map<String, num> dataMap = {
      'Masa Músculo Esquelética': anthroData.smm!,
      'Masa grasa': anthroData.fatMass!,
      'Porcentaje grasa': anthroData.bodyFatPercentage!,
      'IMC': anthroData.bmi!,
      'ICC': anthroData.whr!,
    };

    final alertValues = <String, num>{};
    for (final entry in dataMap.entries) {
      final metric = metrics[entry.key];
      if (metric == null) continue;

      if (entry.value < metric.min || entry.value > metric.max) {
        alertValues[entry.key] = entry.value;
      }
    }

    return (ranges, alertValues);
  }
}