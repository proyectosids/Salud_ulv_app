import 'package:salud_ulv_app/src/core/models/personal_info.dart';

// UC-502. Interfaces aparte de IMemberLocalRepo para no obligar a quienes ya
// la implementan.

abstract class IPersonalInfoLocalRepo {
  Future<PersonalInfo> getPersonalInfo(String userUUID);
  Future<void> savePersonalInfo(String userUUID, PersonalInfo info);
}

abstract class IPersonalInfoRemoteRepo {
  /// Datos guardados en el servidor; null en lo que no se ha ingresado.
  Future<PersonalInfo> fetch();
  Future<void> save(PersonalInfo info);
}

class PersonalInfoRequestException implements Exception {
  final String message;
  const PersonalInfoRequestException(this.message);

  @override
  String toString() => message;
}
