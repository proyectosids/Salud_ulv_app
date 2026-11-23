
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
// UC-303: modelo del resultado de la comparación
import 'package:salud_ulv_app/src/core/models/anthropometrics_comparison.dart';

abstract class AnthroState {}

class AnthroInitial extends AnthroState{}
class AnthroLoading extends AnthroState{}
class AnthroEmpty extends AnthroState{}
class AnthroNotLoaded extends AnthroState{}
class AnthroSaved extends AnthroState{}

class AnthroSyncPendingState extends AnthroState{}
class AnthroSent extends AnthroState{}


// UC-005: resultado de consultar si el registro es actualizable
class AnthroUpdatableChecked extends AnthroState{
  final bool canUpdate;
  AnthroUpdatableChecked(this.canUpdate);
}


class AnthroRecentLoaded extends AnthroState{
  final Anthropometrics? data;
  AnthroRecentLoaded(this.data);
}


// Shared
class AnthroListLoaded extends AnthroState{
  final List<Anthropometrics>? data;
  AnthroListLoaded(this.data);
}



class AnthroFieldListLoaded extends AnthroState{
  final List<Map<String, dynamic>>? data;
  AnthroFieldListLoaded(this.data);
}

class AnthroEvaluated extends AnthroState{
  final Map<String, ({num max, num min})>? anthroRanges;
  final Map<String, num>? anthroAlerts;
  AnthroEvaluated(this.anthroRanges, this.anthroAlerts);
}


// UC-303: resultado de comparar dos registros
class AnthroCompared extends AnthroState{
  final AnthroComparison comparison;
  AnthroCompared(this.comparison);
}


class AnthroError extends AnthroState{
  final String message;
  AnthroError(this.message);
}
