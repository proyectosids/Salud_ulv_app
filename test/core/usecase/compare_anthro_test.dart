import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics_comparison.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/anthropometric_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/compare_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_state.dart';

// UC-303 · pruebas del caso de uso y del gestor de estados.

/// Repositorio en memoria: solo implementa lo que usa la comparación.
class _FakeAnthroRepo implements IAnthropometricLocalRepo {
  _FakeAnthroRepo(List<Anthropometrics> records)
    : _records = {for (final r in records) r.anthropometricID!: r};

  final Map<String, Anthropometrics> _records;

  @override
  Future<Anthropometrics?> getById(String userUUID, String id) async =>
      _records[id];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSession implements ICurrentUserSession {
  _FakeSession(this.uuid);

  final String? uuid;

  @override
  Future<String?> getCurrentUserUUID() async => uuid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Anthropometrics _record(
  String id, {
  required DateTime at,
  double height = 170,
  double weight = 80,
  double bmi = 27.7,
  double smm = 0,
  double fatMass = 0,
  double bodyFat = 0,
  double whr = 0,
}) {
  return Anthropometrics(
    anthropometricID: id,
    userID: 'user-1',
    height: height,
    weight: weight,
    bmi: bmi,
    smm: smm,
    fatMass: fatMass,
    bodyFatPercentage: bodyFat,
    whr: whr,
    registeredAt: at,
  );
}

CompareAnthroUsecase _usecase(
  List<Anthropometrics> records, {
  String? uuid = 'user-1',
}) => CompareAnthroUsecase(_FakeAnthroRepo(records), _FakeSession(uuid));

void main() {
  final jan = DateTime(2026, 1, 1, 9);
  final feb = DateTime(2026, 2, 1, 9);

  group('CompareAnthroUsecase', () {
    test('el registro más antiguo es "anterior" sin importar el orden elegido',
        () async {
      final usecase = _usecase([
        _record('old', at: jan),
        _record('new', at: feb),
      ]);

      final a = await usecase.execute('old', 'new');
      final b = await usecase.execute('new', 'old');

      for (final comparison in [a, b]) {
        expect(comparison.previous.anthropometricID, 'old');
        expect(comparison.current.anthropometricID, 'new');
        expect(comparison.daysBetween, 31);
      }
    });

    test('calcula cambio absoluto y porcentaje de disminución', () async {
      final usecase = _usecase([
        _record('old', at: jan, weight: 80),
        _record('new', at: feb, weight: 72),
      ]);

      final comparison = await usecase.execute('old', 'new');
      final weight = comparison.basicMetrics.firstWhere((m) => m.key == 'Peso');

      expect(weight.absoluteChange, -8);
      expect(weight.percentageChange, closeTo(-10, 1e-9));
      expect(weight.trend, AnthroTrend.decreased);
    });

    test('calcula porcentaje de aumento', () async {
      final usecase = _usecase([
        _record('old', at: jan, height: 160),
        _record('new', at: feb, height: 168),
      ]);

      final comparison = await usecase.execute('old', 'new');
      final height = comparison.basicMetrics.firstWhere(
        (m) => m.key == 'Altura',
      );

      expect(height.percentageChange, closeTo(5, 1e-9));
      expect(height.trend, AnthroTrend.increased);
    });

    test('solo con datos básicos no incluye métricas avanzadas', () async {
      final usecase = _usecase([
        _record('old', at: jan),
        _record('new', at: feb),
      ]);

      final comparison = await usecase.execute('old', 'new');

      expect(comparison.basicMetrics, hasLength(3));
      expect(comparison.hasAdvancedMetrics, isFalse);
    });

    test('si solo uno tiene datos avanzados, no se comparan los avanzados',
        () async {
      final usecase = _usecase([
        _record('old', at: jan),
        _record(
          'new',
          at: feb,
          smm: 35,
          fatMass: 8,
          bodyFat: 20,
          whr: 0.8,
        ),
      ]);

      final comparison = await usecase.execute('old', 'new');

      expect(comparison.hasAdvancedMetrics, isFalse);
    });

    test('con avanzados en ambos incluye las 4 métricas avanzadas', () async {
      final usecase = _usecase([
        _record('old', at: jan, smm: 33, fatMass: 9, bodyFat: 22, whr: 0.85),
        _record('new', at: feb, smm: 35, fatMass: 8, bodyFat: 20, whr: 0.8),
      ]);

      final comparison = await usecase.execute('old', 'new');

      expect(comparison.advancedMetrics.map((m) => m.key), [
        'Masa Músculo Esquelética',
        'Masa grasa',
        'Porcentaje grasa',
        'ICC',
      ]);
      expect(comparison.allMetrics, hasLength(7));
    });

    test('un cambio menor a lo que se ve en pantalla es "sin cambio"', () async {
      final usecase = _usecase([
        _record('old', at: jan, smm: 33, fatMass: 9, bodyFat: 22, whr: 0.800),
        _record('new', at: feb, smm: 33, fatMass: 9, bodyFat: 22, whr: 0.804),
      ]);

      final comparison = await usecase.execute('old', 'new');
      final whr = comparison.advancedMetrics.firstWhere((m) => m.key == 'ICC');

      // ICC se muestra con 2 decimales: 0.80 → 0.80
      expect(whr.trend, AnthroTrend.unchanged);
      expect(whr.percentageChange, 0);
    });

    test('el porcentaje no está definido si el valor anterior es 0', () async {
      final usecase = _usecase([
        _record('old', at: jan, smm: 33, fatMass: 0, bodyFat: 22, whr: 0.85),
        _record('new', at: feb, smm: 35, fatMass: 4, bodyFat: 20, whr: 0.8),
      ]);

      final comparison = await usecase.execute('old', 'new');
      final fat = comparison.advancedMetrics.firstWhere(
        (m) => m.key == 'Masa grasa',
      );

      expect(fat.absoluteChange, 4);
      expect(fat.percentageChange, isNull);
    });

    test('cuenta cuántas métricas aumentaron, disminuyeron o no cambiaron',
        () async {
      final usecase = _usecase([
        _record('old', at: jan, height: 170, weight: 80, bmi: 27.7),
        _record('new', at: feb, height: 170, weight: 75, bmi: 26.0),
      ]);

      final comparison = await usecase.execute('old', 'new');

      expect(comparison.countByTrend(AnthroTrend.increased), 0);
      expect(comparison.countByTrend(AnthroTrend.decreased), 2);
      expect(comparison.countByTrend(AnthroTrend.unchanged), 1);
    });

    test('rechaza comparar un registro consigo mismo', () {
      final usecase = _usecase([_record('old', at: jan)]);

      expect(
        usecase.execute('old', 'old'),
        throwsA(isA<AnthroComparisonException>()),
      );
    });

    test('rechaza un registro que no existe', () {
      final usecase = _usecase([_record('old', at: jan)]);

      expect(
        usecase.execute('old', 'ghost'),
        throwsA(isA<AnthroComparisonException>()),
      );
    });

    test('rechaza un registro sin datos básicos válidos', () {
      final usecase = _usecase([
        _record('old', at: jan),
        _record('bad', at: feb, weight: 0),
      ]);

      expect(
        usecase.execute('old', 'bad'),
        throwsA(isA<AnthroComparisonException>()),
      );
    });

    test('rechaza comparar sin sesión activa', () {
      final usecase = _usecase([
        _record('old', at: jan),
        _record('new', at: feb),
      ], uuid: null);

      expect(
        usecase.execute('old', 'new'),
        throwsA(isA<AnthroComparisonException>()),
      );
    });

    test('compara en menos de 1 segundo (requisito no funcional)', () async {
      final usecase = _usecase([
        _record('old', at: jan, smm: 33, fatMass: 9, bodyFat: 22, whr: 0.85),
        _record('new', at: feb, smm: 35, fatMass: 8, bodyFat: 20, whr: 0.8),
      ]);

      final stopwatch = Stopwatch()..start();
      await usecase.execute('old', 'new');
      stopwatch.stop();

      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 1)));
    });
  });

  group('CompareAnthroBloc', () {
    CompareAnthroBloc blocFor(ICompareAnthroUseCase usecase) =>
        CompareAnthroBloc(compareAnthroUsecase: usecase);

    test('emite Loading y luego Compared con el resultado', () async {
      final bloc = blocFor(
        _usecase([_record('old', at: jan), _record('new', at: feb)]),
      );

      final expectation = expectLater(
        bloc.stream,
        emitsInOrder([isA<AnthroLoading>(), isA<AnthroCompared>()]),
      );
      bloc.add(AnthroCompareEvent('old', 'new'));
      await expectation;
      await bloc.close();
    });

    test('un error de negocio llega al usuario con su mensaje', () async {
      final bloc = blocFor(_usecase([_record('old', at: jan)]));

      final expectation = expectLater(
        bloc.stream,
        emitsInOrder([
          isA<AnthroLoading>(),
          isA<AnthroError>().having(
            (s) => s.message,
            'message',
            'Alguno de los registros seleccionados ya no existe',
          ),
        ]),
      );
      bloc.add(AnthroCompareEvent('old', 'ghost'));
      await expectation;
      await bloc.close();
    });

    test('un error inesperado muestra un mensaje genérico', () async {
      final bloc = blocFor(_ThrowingUsecase());

      final expectation = expectLater(
        bloc.stream,
        emitsInOrder([
          isA<AnthroLoading>(),
          isA<AnthroError>().having(
            (s) => s.message,
            'message',
            'No se pudieron comparar los registros',
          ),
        ]),
      );
      bloc.add(AnthroCompareEvent('a', 'b'));
      await expectation;
      await bloc.close();
    });
  });
}

class _ThrowingUsecase implements ICompareAnthroUseCase {
  @override
  Future<AnthroComparison> execute(String first, String second) async {
    throw StateError('falla de base de datos');
  }
}
