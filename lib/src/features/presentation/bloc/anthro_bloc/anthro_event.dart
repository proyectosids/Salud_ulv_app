
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';

abstract class AnthroEvent {}

class SaveAnthroEvent extends AnthroEvent{
  final Anthropometrics data;
  SaveAnthroEvent(this.data);
}

class AnthroGetRecentEvent extends AnthroEvent{}
class AnthroGetAllEvent extends AnthroEvent{}

class AnthroEvaluationEvent extends AnthroEvent{
  final String anthropometricID;
  AnthroEvaluationEvent(this.anthropometricID);
}

class AnthroGetByFieldEvent extends AnthroEvent{
  final String field;
  AnthroGetByFieldEvent(this.field);
}

class AnthroSyncPending extends AnthroEvent{}

// UC-005: consulta si el registro admite agregar datos avanzados
class AnthroCheckUpdatableEvent extends AnthroEvent{
  final String anthropometricID;
  AnthroCheckUpdatableEvent(this.anthropometricID);
}

// UC-303: solicita comparar dos registros antropométricos (por su ID)
class AnthroCompareEvent extends AnthroEvent{
  final String firstAnthropometricID;
  final String secondAnthropometricID;
  AnthroCompareEvent(this.firstAnthropometricID, this.secondAnthropometricID);
}

// Admin
class AnthroGetByUserCodeEvent extends AnthroEvent{
  final String userCode;
  AnthroGetByUserCodeEvent(this.userCode);
}