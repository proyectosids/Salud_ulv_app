
import 'package:salud_ulv_app/src/core/models/personal_info.dart';
import 'package:salud_ulv_app/src/core/models/user.dart';

abstract class IGetProfileInfoUsecase {
  Future<IUser?> execute();
}

abstract class ICanChangeRole{
  Future<bool> execute();
}

abstract class ISelectRoleUseCase{
  Future<String?> execute(String role);
}

abstract class ISetGenderUseCase{
  Future<void> execute(String gender);
}

// UC-502: datos personales.
abstract class ILoadPersonalInfoUseCase {
  Future<PersonalInfo> execute();
}

abstract class ISavePersonalInfoUseCase {
  Future<void> execute(PersonalInfo info);
}

abstract class IGetUserNameUseCase {
  Future<List<String>?> execute();
}