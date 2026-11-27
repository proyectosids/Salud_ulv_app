import 'package:salud_ulv_app/src/core/models/exercise_summaries.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/excercise_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/services/exercise_services.dart';

// UC-204 · SUMATORIA POR PERIODO
//
// CAMBIOS:
//  - La sumatoria ahora usa SOLO las actividades del periodo elegido (antes
//    sumaba todos los registros sin importar la semana, mes o año).
//  - Un periodo sin actividades devuelve un resumen vacío (recordCount 0) en
//    lugar de null; null queda para "sin sesión" o "sin ningún registro".
//  - Agrega la serie por día/mes, los valores por actividad y el resumen del
//    periodo anterior (gráficas y comparación del historial completo).
//  - 'Velocidad' sale de la velocidad promedio (avgSpeed, m/s), no de la máxima.
//  - Running también resume 'Pasos por minuto' (ciclismo no registra cadencia).
//  - En ritmo, velocidad y cadencia un 0 significa "sin dato" y no se promedia.

/// Datos que no se suman a lo largo del tiempo: se promedian.
const Set<String> averagedSummaryMetrics = {
  'Ritmo',
  'Velocidad',
  'Pasos por minuto',
};

class GetExerciseSummaryUseCase implements IGetExerciseSummary {
  final IExerciseLocalRepo exerciseLocalRepo;
  final ICurrentUserSession currentUserSession;
  final DateTime Function() now;

  const GetExerciseSummaryUseCase(
    this.exerciseLocalRepo,
    this.currentUserSession, {
    this.now = DateTime.now,
  });

  @override
  Future<IExerciseSummary?> execute(SummaryPeriod period) async {
    final userUUID = await currentUserSession.getCurrentUserUUID();
    if (userUUID == null) return null;

    final data = await exerciseLocalRepo.getAll(userUUID);
    if (data == null || data.isEmpty) return null;

    final extractors = _extractorsFor(data.first);
    if (extractors == null) return null;

    final (start, end) = _rangeFor(period, now());
    final (previousStart, previousEnd) = _previousRange(period, start);
    final inRange = _within(data, start, end);

    return AerobicExerciseSummary(
      recordCount: inRange.length,
      startDate: start,
      endDate: end,
      metrics: _summarize(inRange, extractors),
      previousMetrics: _summarize(
        _within(data, previousStart, previousEnd),
        extractors,
      ),
      samples: {
        for (final entry in extractors.entries)
          entry.key: _valuesOf(inRange, entry.key, entry.value),
      },
      buckets: [
        for (final (from, to) in _bucketRanges(period, start, end))
          (
            start: from,
            values: {
              for (final entry
                  in _summarize(_within(inRange, from, to), extractors).entries)
                entry.key: averagedSummaryMetrics.contains(entry.key)
                    ? entry.value.average ?? 0
                    : entry.value.sum,
            },
          ),
      ],
    );
  }
}

typedef _Extractor = num? Function(IPhysicalActivity activity);

/// Datos que se resumen según el ejercicio, en el orden en que se muestran.
Map<String, _Extractor>? _extractorsFor(IPhysicalActivity sample) {
  if (sample is! IAerobics) return null;

  IAerobics aerobic(IPhysicalActivity a) => a as IAerobics;

  final shared = <String, _Extractor>{
    'Distancia': (a) => aerobic(a).distance,
    'Duración': (a) => a.duration?.inSeconds,
    'Calorias quemadas': (a) => a.caloriesBurned,
    'Elevación': (a) => aerobic(a).elevationGain,
    'Ritmo': (a) => aerobic(a).avgPace,
  };

  return switch (sample) {
    Walk() => {
      'Pasos': (a) => (a as Walk).steps,
      ...shared,
      'Pasos por minuto': (a) => aerobic(a).avgCadence,
    },
    Running() => {
      ...shared,
      'Velocidad': (a) => (a as Running).avgSpeed,
      'Pasos por minuto': (a) => aerobic(a).avgCadence,
    },
    Cycling() => {...shared, 'Velocidad': (a) => (a as Cycling).avgSpeed},
    _ => null,
  };
}

List<IPhysicalActivity> _within(
  List<IPhysicalActivity> data,
  DateTime start,
  DateTime end,
) => data.where((activity) {
  final date = activity.registeredAt;
  if (date == null) return false;
  return !date.isBefore(start) && date.isBefore(end);
}).toList();

List<double> _valuesOf(
  List<IPhysicalActivity> data,
  String metric,
  _Extractor extract,
) {
  final averaged = averagedSummaryMetrics.contains(metric);
  return [
    for (final activity in data)
      if (extract(activity) case final num value
          when value.isFinite && (!averaged || value > 0))
        value.toDouble(),
  ];
}

Map<String, MetricSummary> _summarize(
  List<IPhysicalActivity> data,
  Map<String, _Extractor> extractors,
) => {
  for (final entry in extractors.entries)
    entry.key: entry.key == 'Ritmo'
        ? _summarizePace(data, entry.value)
        : _summarizeField(_valuesOf(data, entry.key, entry.value)),
};

// CAMBIO (ritmo): el promedio del periodo es tiempo total / distancia total.
// Antes era la media de los ritmos, y una salida de 1 minuto pesaba igual que
// una de 1 hora. Mínimo y máximo siguen saliendo de cada actividad.
MetricSummary _summarizePace(List<IPhysicalActivity> data, _Extractor extract) {
  final summary = _summarizeField(_valuesOf(data, 'Ritmo', extract));

  var time = Duration.zero;
  var meters = 0.0;
  for (final activity in data) {
    if ((extract(activity) ?? 0) <= 0) continue; // sin dato
    time += activity.duration ?? Duration.zero;
    meters += (activity as IAerobics).distance ?? 0;
  }

  return (
    sum: summary.sum,
    average: calculatePace(time, meters),
    min: summary.min,
    max: summary.max,
    count: summary.count,
  );
}

MetricSummary _summarizeField(List<double> values) {
  if (values.isEmpty) {
    return (sum: 0, average: 0, min: 0, max: 0, count: 0);
  }

  final sum = values.fold<double>(0, (acc, v) => acc + v);

  return (
    sum: sum,
    average: sum / values.length,
    min: values.reduce((a, b) => a < b ? a : b),
    max: values.reduce((a, b) => a > b ? a : b),
    count: values.length,
  );
}

// Las fechas se arman con año/mes/día (no sumando Duration) para que un cambio
// de horario no mueva los límites.
(DateTime, DateTime) _rangeFor(SummaryPeriod period, DateTime now) {
  switch (period) {
    case SummaryPeriod.week:
      final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
      return (monday, DateTime(monday.year, monday.month, monday.day + 7));
    case SummaryPeriod.month:
      return (
        DateTime(now.year, now.month, 1),
        DateTime(now.year, now.month + 1, 1),
      );
    case SummaryPeriod.year:
      return (DateTime(now.year, 1, 1), DateTime(now.year + 1, 1, 1));
  }
}

(DateTime, DateTime) _previousRange(SummaryPeriod period, DateTime start) =>
    _rangeFor(period, DateTime(start.year, start.month, start.day - 1));

List<(DateTime, DateTime)> _bucketRanges(
  SummaryPeriod period,
  DateTime start,
  DateTime end,
) {
  DateTime next(DateTime from) => period == SummaryPeriod.year
      ? DateTime(from.year, from.month + 1, 1)
      : DateTime(from.year, from.month, from.day + 1);

  return [
    for (var from = start; from.isBefore(end); from = next(from))
      (from, next(from)),
  ];
}
