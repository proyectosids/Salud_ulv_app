import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
// UC-303: modelo del resultado de la comparación
import 'package:salud_ulv_app/src/core/models/anthropometrics_comparison.dart';

// User use cases
abstract class ISaveAnthroUseCase {
  Future<void> saveBasics(Anthropometrics data);
  Future<void> saveAdvanced(Anthropometrics data);
  Future<bool> canUpdateAdvanced(String anthropometricID); 
}

abstract class IGetRecentAnthroUseCase {
  Future<Anthropometrics?> execute();
}

abstract class IGetAllAnthroUseCase {  // Shared
  Future<List<Anthropometrics>?> execute();
}

abstract class IGetByFieldAnthroUseCase {
  Future<List<Map<String, dynamic>>?> execute(String field);
}

abstract class ICheckAnthroUseCase {
  Future<(Map<String,({num min, num max})>?, Map<String, num>?)> execute(String anthropometricID);

}

abstract class ISendAnthroUseCase {
  Future<bool> execute();
}

// UC-303: compara dos registros antropométricos del usuario en sesión.
// Lanza [AnthroComparisonException] (mensaje listo para mostrar) si los
// registros no se pueden comparar.
abstract class ICompareAnthroUseCase {
  Future<AnthroComparison> execute(
    String firstAnthropometricID,
    String secondAnthropometricID,
  );
}







// Admin use cases
abstract class IGetByUserCodeAdminUseCase {
  Future<List<Anthropometrics>?> execute(String input);
}

abstract class IGetByCodeAndFieldAnthroAdminUseCase {
  Future<List<Map<String, dynamic>>?> execute(String input, String field);
}
