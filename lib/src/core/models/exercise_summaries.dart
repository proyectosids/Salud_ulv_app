enum SummaryPeriod { week, month, year }


typedef MetricSummary = ({
  double sum,
  double? average,
  double? min,
  double? max,
  int count,
});



/// UC-204: un tramo del periodo (un día en semana y mes, un mes en año) con el
/// valor de cada dato en ese tramo.
typedef SummaryBucket = ({DateTime start, Map<String, double> values});

// CAMBIO (UC-204): se agregaron [buckets], [samples] y [previousMetrics] para las
// gráficas del historial completo y la comparación con el periodo anterior.
abstract class IExerciseSummary {
  int recordCount;
  DateTime? startDate;
  DateTime? endDate;
  Map<String, MetricSummary> metrics;

  /// Serie del periodo, en orden cronológico (líneas y barras).
  List<SummaryBucket> buckets;

  /// Valor de cada actividad del periodo, por dato (histograma).
  Map<String, List<double>> samples;

  /// Mismos datos en el periodo anterior (semana, mes o año previo).
  Map<String, MetricSummary> previousMetrics;

  IExerciseSummary({
    required this.recordCount,
    required this.startDate,
    required this.endDate,
    required this.metrics,
    this.buckets = const [],
    this.samples = const {},
    this.previousMetrics = const {},
  });
}

class AerobicExerciseSummary extends IExerciseSummary {
  AerobicExerciseSummary({
    required super.recordCount,
    required super.startDate,
    required super.endDate,
    required super.metrics,
    super.buckets,
    super.samples,
    super.previousMetrics,
  });
}

// class WalkExerciseSummary extends AerobicExerciseSummary {
//   WalkExerciseSummary({
//     required super.recordCount,
//     required super.startDate,
//     required super.endDate,
//     required super.metrics,
//   });
// }