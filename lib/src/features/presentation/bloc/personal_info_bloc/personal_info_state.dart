import 'package:salud_ulv_app/src/core/models/personal_info.dart';

abstract class PersonalInfoState {
  /// Último dato guardado que se conoce.
  final PersonalInfo info;
  const PersonalInfoState(this.info);
}

class PersonalInfoLoading extends PersonalInfoState {
  const PersonalInfoLoading() : super(const PersonalInfo());
}

class PersonalInfoReady extends PersonalInfoState {
  const PersonalInfoReady(super.info);
}

class PersonalInfoSaving extends PersonalInfoState {
  const PersonalInfoSaving(super.info);
}

class PersonalInfoSaved extends PersonalInfoState {
  const PersonalInfoSaved(super.info);
}

class PersonalInfoSaveFailed extends PersonalInfoState {
  final String message;
  const PersonalInfoSaveFailed(super.info, this.message);
}
