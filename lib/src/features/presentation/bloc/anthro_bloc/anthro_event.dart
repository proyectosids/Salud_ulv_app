
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
// UC-304: periodo del historial completo
import 'package:salud_ulv_app/src/core/models/anthropometrics_history.dart';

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

// CAMBIO (envío): revisa si hay que mostrar el aviso de datos compartidos.
// Sustituye a AnthroSyncPending: la pantalla ya no dispara el envío.
class AnthroSharedNoticeRequested extends AnthroEvent{}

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

// UC-304: consulta el historial completo para un periodo
class AnthroHistoryRequested extends AnthroEvent{
  final AnthroHistoryPeriod period;
  AnthroHistoryRequested(this.period);
}

// Admin
class AnthroGetByUserCodeEvent extends AnthroEvent{
  final String userCode;
  AnthroGetByUserCodeEvent(this.userCode);
}