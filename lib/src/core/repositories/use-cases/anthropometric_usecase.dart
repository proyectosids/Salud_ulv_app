import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';

// User use cases
abstract class ISaveAnthroUseCase {
  Future<void> saveBasics(Anthropometrics data);
  Future<void> saveAdvanced(Anthropometrics data);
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

abstract class ICheckRecentAnthroUseCase {
  Future<(Map<String,({num min, num max})>?, Map<String, num>?)> execute();

}

abstract class ISendAnthroUseCase {
  Future<bool> execute();
}







// Admin use cases
abstract class IGetByUserCodeAdminUseCase {
  Future<List<Anthropometrics>?> execute(String input);
}

abstract class IGetByCodeAndFieldAnthroAdminUseCase {
  Future<List<Map<String, dynamic>>?> execute(String input, String field);
}
