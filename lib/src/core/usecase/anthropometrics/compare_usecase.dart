import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics_comparison.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/anthropometric_usecase.dart';

// UC-303 · CASO DE USO (archivo nuevo)
// Compara dos registros antropométricos del usuario en sesión.
//
// Solo lee de la base local (dos consultas por llave primaria) y calcula en
// memoria, así que cumple con holgura el requisito de comparar en menos de
// 1 segundo. Si algún día tardara más, lo reporta en el log de depuración.
class CompareAnthroUsecase implements ICompareAnthroUseCase {
  final IAnthropometricLocalRepo anthropometricRepo;
  final ICurrentUserSession currentUserSession;

  const CompareAnthroUsecase(this.anthropometricRepo, this.currentUserSession);

  static const _maxExpectedDuration = Duration(seconds: 1);

  @override
  Future<AnthroComparison> execute(
    String firstAnthropometricID,
    String secondAnthropometricID,
  ) async {
    final stopwatch = Stopwatch()..start();

    if (firstAnthropometricID == secondAnthropometricID) {
      throw const AnthroComparisonException(
        'Selecciona dos registros distintos para comparar',
      );
    }

    final userUUID = await currentUserSession.getCurrentUserUUID();
    if (userUUID == null) {
      throw const AnthroComparisonException(
        'No hay una sesión activa para comparar registros',
      );
    }

    final records = await Future.wait([
      anthropometricRepo.getById(userUUID, firstAnthropometricID),
      anthropometricRepo.getById(userUUID, secondAnthropometricID),
    ]);
    final first = records[0];
    final second = records[1];

    // Regla de negocio: el usuario debe tener registros válidos.
    if (first == null || second == null) {
      throw const AnthroComparisonException(
        'Alguno de los registros seleccionados ya no existe',
      );
    }
    if (!_isValid(first) || !_isValid(second)) {
      throw const AnthroComparisonException(
        'Alguno de los registros no tiene datos válidos para comparar',
      );
    }

    // El más antiguo es el punto de partida de la comparación. Si tienen la
    // misma fecha, se respeta el orden en que se eligieron.
    final firstIsOlder = !first.registeredAt!.isAfter(second.registeredAt!);
    final previous = firstIsOlder ? first : second;
    final current = firstIsOlder ? second : first;

    final comparison = AnthroComparison(
      previous: previous,
      current: current,
      basicMetrics: _basicMetrics(previous, current),
      // Los avanzados solo se comparan si ambos registros los tienen.
      advancedMetrics: _hasAdvancedData(previous) && _hasAdvancedData(current)
          ? _advancedMetrics(previous, current)
          : const [],
    );

    stopwatch.stop();
    if (stopwatch.elapsed > _maxExpectedDuration) {
      debugPrint(
        'UC-303: la comparación tardó ${stopwatch.elapsedMilliseconds} ms '
        '(el requisito es menos de 1000 ms)',
      );
    }

    return comparison;
  }

  /// Un registro es comparable si tiene fecha y los datos básicos completos
  /// y positivos (altura, peso e IMC).
  bool _isValid(Anthropometrics record) {
    return record.registeredAt != null &&
        (record.height ?? 0) > 0 &&
        (record.weight ?? 0) > 0 &&
        (record.bmi ?? 0) > 0;
  }

  /// Mismo criterio que EvalAnthroUseCase: la masa músculo esquelética es 0
  /// mientras el registro no tenga datos avanzados (su rango válido empieza
  /// en 20, por lo que 0 nunca es un valor real).
  bool _hasAdvancedData(Anthropometrics record) => (record.smm ?? 0) > 0;

  List<AnthroMetricComparison> _basicMetrics(
    Anthropometrics previous,
    Anthropometrics current,
  ) {
    return [
      AnthroMetricComparison(
        key: 'Altura',
        title: 'Altura',
        shortTitle: 'Altura',
        unit: 'cm',
        previousValue: previous.height!,
        currentValue: current.height!,
      ),
      AnthroMetricComparison(
        key: 'Peso',
        title: 'Peso',
        shortTitle: 'Peso',
        unit: 'kg',
        previousValue: previous.weight!,
        currentValue: current.weight!,
      ),
      AnthroMetricComparison(
        key: 'IMC',
        title: 'Índice de masa corporal',
        shortTitle: 'IMC',
        unit: 'kg/m²',
        previousValue: previous.bmi!,
        currentValue: current.bmi!,
      ),
    ];
  }

  List<AnthroMetricComparison> _advancedMetrics(
    Anthropometrics previous,
    Anthropometrics current,
  ) {
    return [
      AnthroMetricComparison(
        key: 'Masa Músculo Esquelética',
        title: 'Masa músculo esquelética',
        shortTitle: 'SMM',
        unit: 'kg',
        previousValue: previous.smm ?? 0,
        currentValue: current.smm ?? 0,
      ),
      AnthroMetricComparison(
        key: 'Masa grasa',
        title: 'Masa grasa',
        shortTitle: 'M. grasa',
        unit: 'kg',
        previousValue: previous.fatMass ?? 0,
        currentValue: current.fatMass ?? 0,
      ),
      AnthroMetricComparison(
        key: 'Porcentaje grasa',
        title: 'Grasa corporal',
        shortTitle: '% grasa',
        unit: '%',
        previousValue: previous.bodyFatPercentage ?? 0,
        currentValue: current.bodyFatPercentage ?? 0,
      ),
      AnthroMetricComparison(
        key: 'ICC',
        title: 'Índice cintura-cadera',
        shortTitle: 'ICC',
        unit: '',
        previousValue: previous.whr ?? 0,
        currentValue: current.whr ?? 0,
        decimals: 2,
      ),
    ];
  }
}
