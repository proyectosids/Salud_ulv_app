import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics_history.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/anthropometric_usecase.dart';

// UC-304 · CASO DE USO (archivo nuevo)
// Historial completo del usuario en sesión, leído de la base local.
//
// Regla de negocio: solo entran registros válidos y completos (con
// identificador, fecha, altura, peso e IMC).
class GetAnthroHistoryUsecase implements IGetAnthroHistoryUseCase {
  const GetAnthroHistoryUsecase(
    this.anthropometricRepo,
    this.currentUserSession, {
    this.now = DateTime.now,
  });

  final IAnthropometricLocalRepo anthropometricRepo;
  final ICurrentUserSession currentUserSession;
  final DateTime Function() now;

  /// null cuando no hay sesión o ningún registro válido.
  @override
  Future<AnthroHistory?> execute(AnthroHistoryPeriod period) async {
    final userUUID = await currentUserSession.getCurrentUserUUID();
    if (userUUID == null) return null;

    final data = await anthropometricRepo.getAll(userUUID);
    final records = (data ?? const <Anthropometrics>[]).where(_isValid).toList()
      ..sort((a, b) => b.registeredAt!.compareTo(a.registeredAt!));
    if (records.isEmpty) return null;

    final today = now();
    // Con año/mes/día (sin sumar Duration) para que un cambio de horario no
    // mueva los límites. El día 0 del mes siguiente es el último del actual.
    final (start, end) = switch (period) {
      AnthroHistoryPeriod.month => (
        DateTime(today.year, today.month, 1),
        DateTime(today.year, today.month + 1, 0),
      ),
      AnthroHistoryPeriod.year => (
        DateTime(today.year, 1, 1),
        DateTime(today.year, 12, 31),
      ),
      AnthroHistoryPeriod.all => (
        _dayOf(records.last.registeredAt!),
        _dayOf(records.first.registeredAt!),
      ),
    };

    // Del más antiguo al más reciente, que es como se grafican.
    final inRange = [
      for (final record in records.reversed)
        if (!_dayOf(record.registeredAt!).isBefore(start) &&
            !_dayOf(record.registeredAt!).isAfter(end))
          record,
    ];

    final series = <AnthroSeries>[];
    for (final attribute in anthroAttributes) {
      final points = <AnthroPoint>[
        for (final record in inRange)
          if (attribute.valueOf(record) case final double value)
            (date: record.registeredAt!, value: value),
      ];
      if (points.isNotEmpty) {
        series.add(AnthroSeries(attribute: attribute, points: points));
      }
    }

    return AnthroHistory(
      period: period,
      records: records,
      periodRecordCount: inRange.length,
      startDate: start,
      endDate: end,
      series: series,
    );
  }

  bool _isValid(Anthropometrics record) =>
      record.anthropometricID != null &&
      record.registeredAt != null &&
      (record.height ?? 0) > 0 &&
      (record.weight ?? 0) > 0 &&
      (record.bmi ?? 0) > 0;

  static DateTime _dayOf(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}
