import 'package:salud_ulv_app/src/core/models/personal_info.dart';

abstract class PersonalInfoEvent {}

class LoadPersonalInfoEvent extends PersonalInfoEvent {}

class SavePersonalInfoEvent extends PersonalInfoEvent {
  final PersonalInfo info;
  SavePersonalInfoEvent(this.info);
}
