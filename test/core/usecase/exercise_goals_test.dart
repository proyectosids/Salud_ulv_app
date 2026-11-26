import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/core/models/exercise_goal.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/exercise_goal_usecases.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_exercise_goals.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/set_exercise_goal.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_state.dart';

import '../../helpers/fake_exercise_goals.dart';

// UC-208 · metas de ejercicio: reglas del modelo, casos de uso y bloc.

const walk = ExerciseCategoryIds.walk;
const running = ExerciseCategoryIds.running;
const cycling = ExerciseCategoryIds.cycling;

void main() {
  group('valores predeterminados (condicional de la especificación)', () {
    test('caminatas 4000 pasos, running 3 km, ciclismo 7 km', () {
      final goals = ExerciseGoals.defaults();
      expect(goals.targetFor(walk), 4000);
      expect(goals.targetFor(running), 3);
      expect(goals.targetFor(cycling), 7);
    });

    test('la unidad la define el ejercicio', () {
      expect(ExerciseGoalRules.unitFor(walk), GoalUnit.steps);
      expect(ExerciseGoalRules.unitFor(running), GoalUnit.kilometers);
      expect(ExerciseGoalRules.unitFor(cycling), GoalUnit.kilometers);
    });

    test('ninguna meta cuenta como propia mientras no se establezca', () {
      final goals = ExerciseGoals.defaults();
      for (final id in ExerciseGoalRules.categories) {
        expect(goals.isCustom(id), isFalse);
      }
    });
  });

  group('validación', () {
    test('acepta valores dentro de rango', () {
      expect(ExerciseGoalRules.validate(walk, 8000), isNull);
      expect(ExerciseGoalRules.validate(running, 5.5), isNull);
      expect(ExerciseGoalRules.validate(cycling, 20), isNull);
    });

    test('rechaza nulo, cero, negativos y no finitos', () {
      for (final id in ExerciseGoalRules.categories) {
        expect(ExerciseGoalRules.validate(id, null), isNotNull);
        expect(ExerciseGoalRules.validate(id, 0), isNotNull);
        expect(ExerciseGoalRules.validate(id, -3), isNotNull);
        expect(ExerciseGoalRules.validate(id, double.nan), isNotNull);
        expect(ExerciseGoalRules.validate(id, double.infinity), isNotNull);
      }
    });

    test('rechaza pasos con decimales y valores fuera de los límites', () {
      expect(ExerciseGoalRules.validate(walk, 4000.5), isNotNull);
      expect(ExerciseGoalRules.validate(walk, 99), isNotNull);
      expect(ExerciseGoalRules.validate(walk, 100001), isNotNull);
      expect(ExerciseGoalRules.validate(running, 0.4), isNotNull);
      expect(ExerciseGoalRules.validate(running, 101), isNotNull);
      expect(ExerciseGoalRules.validate(cycling, 501), isNotNull);
    });

    test('rechaza un ejercicio que no admite metas', () {
      expect(ExerciseGoalRules.validate(99, 10), isNotNull);
    });

    test('los límites son válidos', () {
      expect(ExerciseGoalRules.validate(walk, 100), isNull);
      expect(ExerciseGoalRules.validate(walk, 100000), isNull);
      expect(ExerciseGoalRules.validate(running, 0.5), isNull);
      expect(ExerciseGoalRules.validate(cycling, 500), isNull);
    });
  });

  group('ExerciseGoals.fromSaved', () {
    test('las guardadas se imponen y el resto queda predeterminado', () {
      final goals = ExerciseGoals.fromSaved(const [
        ExerciseGoal(categoryID: running, target: 10),
      ]);
      expect(goals.targetFor(running), 10);
      expect(goals.isCustom(running), isTrue);
      expect(goals.targetFor(walk), 4000);
      expect(goals.isCustom(walk), isFalse);
    });

    test('ignora metas con valor inválido o de ejercicios desconocidos', () {
      final goals = ExerciseGoals.fromSaved(const [
        ExerciseGoal(categoryID: walk, target: -5),
        ExerciseGoal(categoryID: 99, target: 10),
      ]);
      expect(goals.targetFor(walk), 4000);
      expect(goals.isCustom(walk), isFalse);
      expect(goals.isCustom(99), isFalse);
    });
  });

  group('GetExerciseGoalsUseCase', () {
    test('sin sesión devuelve las predeterminadas', () async {
      final useCase = GetExerciseGoalsUseCase(
        FakeExerciseGoalRepo(),
        FakeGoalUserSession(null),
      );
      final goals = await useCase.execute();
      expect(goals.targetFor(walk), 4000);
    });

    test('devuelve solo las metas de la persona con sesión', () async {
      final repo = FakeExerciseGoalRepo();
      await repo.save(
        const ExerciseGoal(userUUID: 'ana', categoryID: walk, target: 6000),
      );
      await repo.save(
        const ExerciseGoal(userUUID: 'beto', categoryID: walk, target: 9000),
      );

      final ana = await GetExerciseGoalsUseCase(
        repo,
        FakeGoalUserSession('ana'),
      ).execute();
      final beto = await GetExerciseGoalsUseCase(
        repo,
        FakeGoalUserSession('beto'),
      ).execute();

      expect(ana.targetFor(walk), 6000);
      expect(beto.targetFor(walk), 9000);
    });
  });

  group('SetExerciseGoalUseCase', () {
    late FakeExerciseGoalRepo repo;
    late FakeGoalUserSession session;
    late SetExerciseGoalUseCase useCase;

    setUp(() {
      repo = FakeExerciseGoalRepo();
      session = FakeGoalUserSession('ana');
      useCase = SetExerciseGoalUseCase(repo, session);
    });

    test('guarda la meta y devuelve las metas actualizadas', () async {
      final goals = await useCase.execute(walk, 7500);

      expect(goals.targetFor(walk), 7500);
      expect(goals.isCustom(walk), isTrue);
      expect(repo.rows['ana']![walk]!.target, 7500);
    });

    test('modificarla reemplaza el valor anterior (sin duplicar)', () async {
      await useCase.execute(running, 5);
      final goals = await useCase.execute(running, 8);

      expect(goals.targetFor(running), 8);
      expect(repo.rows['ana']!.length, 1);
    });

    test('cada ejercicio tiene su propia meta', () async {
      await useCase.execute(walk, 5000);
      final goals = await useCase.execute(cycling, 15);

      expect(goals.targetFor(walk), 5000);
      expect(goals.targetFor(cycling), 15);
      expect(goals.isCustom(running), isFalse);
    });

    test('un valor inválido no se guarda y explica el motivo', () async {
      await expectLater(
        useCase.execute(walk, 0),
        throwsA(isA<ExerciseGoalInvalid>()),
      );
      expect(repo.rows, isEmpty);
    });

    test('sin sesión no guarda nada', () async {
      session.userUUID = null;
      await expectLater(useCase.execute(walk, 5000), throwsStateError);
      expect(repo.rows, isEmpty);
    });

    test('si el almacenamiento falla, el error se propaga', () async {
      repo.failOnSave = true;
      await expectLater(useCase.execute(walk, 5000), throwsException);
    });
  });

  group('ExerciseGoalsBloc', () {
    late FakeExerciseGoalRepo repo;
    late FakeGoalUserSession session;
    late ExerciseGoalsBloc bloc;

    setUp(() {
      repo = FakeExerciseGoalRepo();
      session = FakeGoalUserSession('ana');
      bloc = ExerciseGoalsBloc(
        getGoalsUseCase: GetExerciseGoalsUseCase(repo, session),
        setGoalUseCase: SetExerciseGoalUseCase(repo, session),
      );
    });
    tearDown(() => bloc.close());

    test('arranca con las metas predeterminadas', () {
      expect(bloc.state, isA<ExerciseGoalsInitial>());
      expect(bloc.state.goals.targetFor(walk), 4000);
    });

    test('cargar trae las metas guardadas', () async {
      await repo.save(
        const ExerciseGoal(userUUID: 'ana', categoryID: cycling, target: 12),
      );

      bloc.add(const LoadExerciseGoalsEvent());
      await bloc.stream.firstWhere((s) => s is ExerciseGoalsLoaded);

      expect(bloc.state.goals.targetFor(cycling), 12);
      expect(bloc.state.goals.isCustom(cycling), isTrue);
    });

    test('si no se pueden leer, conserva las metas que había', () async {
      repo.failOnRead = true;

      bloc.add(const LoadExerciseGoalsEvent());
      await bloc.stream.firstWhere((s) => s is ExerciseGoalsLoaded);

      expect(bloc.state.goals.targetFor(walk), 4000);
    });

    test('cambiar de cuenta y recargar muestra las metas de la nueva', () async {
      await repo.save(
        const ExerciseGoal(userUUID: 'ana', categoryID: walk, target: 6000),
      );
      bloc.add(const LoadExerciseGoalsEvent());
      await bloc.stream.firstWhere((s) => s is ExerciseGoalsLoaded);
      expect(bloc.state.goals.targetFor(walk), 6000);

      session.userUUID = 'beto';
      bloc.add(const LoadExerciseGoalsEvent());
      await bloc.stream.firstWhere(
        (s) => s is ExerciseGoalsLoaded && s.goals.targetFor(walk) == 4000,
      );
      expect(bloc.state.goals.isCustom(walk), isFalse);
    });

    test('guardar emite Saving, Saved (confirmación) y Loaded', () async {
      final states = <ExerciseGoalsState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const SetExerciseGoalEvent(categoryID: running, target: 6));
      await bloc.stream.firstWhere((s) => s is ExerciseGoalsLoaded);
      await sub.cancel();

      expect(states[0], isA<ExerciseGoalSaving>());
      expect(states[1], isA<ExerciseGoalSaved>());
      expect((states[1] as ExerciseGoalSaved).categoryID, running);
      expect(states[1].goals.targetFor(running), 6);
      expect(states[2], isA<ExerciseGoalsLoaded>());
      expect(bloc.state.goals.targetFor(running), 6);
    });

    test(
      'un valor inválido emite Failed con el motivo y no cambia nada',
      () async {
        final states = <ExerciseGoalsState>[];
        final sub = bloc.stream.listen(states.add);

        bloc.add(const SetExerciseGoalEvent(categoryID: walk, target: -1));
        await bloc.stream.firstWhere((s) => s is ExerciseGoalsLoaded);
        await sub.cancel();

        final failed = states.whereType<ExerciseGoalFailed>().single;
        expect(failed.message, isNotEmpty);
        expect(bloc.state.goals.targetFor(walk), 4000);
        expect(repo.rows, isEmpty);
      },
    );

    test(
      'si el guardado falla, avisa del error y conserva la meta anterior',
      () async {
        await repo.save(
          const ExerciseGoal(userUUID: 'ana', categoryID: walk, target: 6000),
        );
        bloc.add(const LoadExerciseGoalsEvent());
        await bloc.stream.firstWhere((s) => s is ExerciseGoalsLoaded);

        repo.failOnSave = true;
        final states = <ExerciseGoalsState>[];
        final sub = bloc.stream.listen(states.add);

        bloc.add(const SetExerciseGoalEvent(categoryID: walk, target: 9000));
        await bloc.stream.firstWhere((s) => s is ExerciseGoalsLoaded);
        await sub.cancel();

        final failed = states.whereType<ExerciseGoalFailed>().single;
        expect(failed.message, contains('No se pudo guardar'));
        expect(states.whereType<ExerciseGoalSaved>(), isEmpty);
        expect(bloc.state.goals.targetFor(walk), 6000);
      },
    );
  });
}
