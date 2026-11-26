import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_preferences_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/auto_recording_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/walk_recording_mode_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_state.dart';

// UC-202 · Fase 2: bloc del ajuste Perfil > Ejercicios > Registro de caminatas.

class _Preferences implements IExercisePreferencesRepo {
  WalkRecordingMode mode = WalkRecordingMode.manual;
  Object? loadError;

  @override
  Future<WalkRecordingMode> loadWalkRecordingMode() async {
    final error = loadError;
    if (error != null) throw error;
    return mode;
  }

  @override
  Future<void> saveWalkRecordingMode(WalkRecordingMode value) async {
    mode = value;
  }
}

class _Permissions implements IAutoRecordingPermissionService {
  AutoRecordingPermissionResult result =
      const AutoRecordingPermissionResult.granted();
  Object? requestError;
  int opened = 0;

  /// Si se asigna, la petición espera a que se complete (permiso en pantalla).
  Future<void>? gate;

  @override
  Future<AutoRecordingPermissionResult> requestForAutomatic() async {
    await gate;
    final error = requestError;
    if (error != null) throw error;
    return result;
  }

  @override
  Future<bool> openSettingsFor(AutoRecordingPermissionResult value) async {
    opened++;
    return true;
  }
}

class _Recorder implements IAutoRecordable {
  bool applies = true;
  final calls = <bool>[];

  @override
  bool get automaticRecordingEnabled => calls.isNotEmpty && calls.last;

  @override
  Future<bool> setAutomaticRecording(bool enabled) async {
    calls.add(enabled);
    return applies;
  }
}

void main() {
  late _Preferences preferences;
  late _Permissions permissions;
  late _Recorder recorder;
  late WalkRecordingModeBloc bloc;
  late List<WalkRecordingModeState> states;

  setUp(() {
    preferences = _Preferences();
    permissions = _Permissions();
    recorder = _Recorder();
    bloc = WalkRecordingModeBloc(
      useCase: WalkRecordingModeUseCase(
        preferences: preferences,
        permissions: permissions,
        recorder: recorder,
      ),
    );
    states = [];
    bloc.stream.listen(states.add);
  });

  tearDown(() => bloc.close());

  Future<void> settle() => pumpEventQueue();

  test('empieza sin leer nada, en manual', () {
    expect(bloc.state, isA<WalkRecordingModeInitial>());
    expect(bloc.state.mode, WalkRecordingMode.manual);
  });

  group('cargar', () {
    test('muestra el modo guardado', () async {
      preferences.mode = WalkRecordingMode.automatic;

      bloc.add(LoadWalkRecordingModeEvent());
      await settle();

      expect(states.single, isA<WalkRecordingModeLoaded>());
      expect(states.single.mode, WalkRecordingMode.automatic);
    });

    test('si no se puede leer, queda en manual', () async {
      preferences.loadError = StateError('sin acceso');

      bloc.add(LoadWalkRecordingModeEvent());
      await settle();

      expect(states.single.mode, WalkRecordingMode.manual);
    });
  });

  group('elegir automático', () {
    test('con permisos: cambia y lo confirma', () async {
      bloc.add(ChangeWalkRecordingModeEvent(WalkRecordingMode.automatic));
      await settle();

      expect(states.map((s) => s.runtimeType), [
        WalkRecordingModeChanging,
        WalkRecordingModeChanged,
        WalkRecordingModeLoaded,
      ]);
      expect(
        (states.first as WalkRecordingModeChanging).target,
        WalkRecordingMode.automatic,
      );
      expect(states.last.mode, WalkRecordingMode.automatic);
      expect(recorder.calls, [true]);
    });

    test('sin permisos: avisa qué falta y el modo no cambia', () async {
      permissions.result =
          const AutoRecordingPermissionResult.alwaysLocationNeeded();

      bloc.add(ChangeWalkRecordingModeEvent(WalkRecordingMode.automatic));
      await settle();

      final missing = states
          .whereType<WalkRecordingModePermissionsMissing>()
          .single;
      expect(missing.canOpenSettings, isTrue);
      expect(missing.message, contains('«Siempre»'));
      expect(missing.mode, WalkRecordingMode.manual);
      expect(states.last, isA<WalkRecordingModeLoaded>());
      expect(states.last.mode, WalkRecordingMode.manual);
      expect(recorder.calls, isEmpty);
    });

    test('si la detección no se enciende, avisa y sigue en manual', () async {
      recorder.applies = false;

      bloc.add(ChangeWalkRecordingModeEvent(WalkRecordingMode.automatic));
      await settle();

      final failed = states.whereType<WalkRecordingModeFailed>().single;
      expect(failed.message, contains('No se pudo activar'));
      expect(states.last.mode, WalkRecordingMode.manual);
    });

    test(
      'un error inesperado se muestra y no deja la pantalla ocupada',
      () async {
        permissions.requestError = StateError('falló el sistema');

        bloc.add(ChangeWalkRecordingModeEvent(WalkRecordingMode.automatic));
        await settle();

        expect(states.whereType<WalkRecordingModeFailed>(), hasLength(1));
        expect(states.last, isA<WalkRecordingModeLoaded>());
      },
    );
  });

  group('volver a manual', () {
    test('cambia y apaga la detección', () async {
      preferences.mode = WalkRecordingMode.automatic;
      bloc.add(LoadWalkRecordingModeEvent());
      await settle();
      states.clear();

      bloc.add(ChangeWalkRecordingModeEvent(WalkRecordingMode.manual));
      await settle();

      expect(states.last.mode, WalkRecordingMode.manual);
      expect(recorder.calls, [false]);
    });
  });

  group('cambio silencioso (p. ej. al cerrar sesión)', () {
    test('apaga el registro automático sin avisos', () async {
      preferences.mode = WalkRecordingMode.automatic;
      bloc.add(LoadWalkRecordingModeEvent());
      await settle();
      states.clear();

      bloc.add(
        ChangeWalkRecordingModeEvent(WalkRecordingMode.manual, silent: true),
      );
      await settle();

      expect(states.map((s) => s.runtimeType), [
        WalkRecordingModeChanging,
        WalkRecordingModeLoaded,
      ]);
      expect(states.last.mode, WalkRecordingMode.manual);
      expect(preferences.mode, WalkRecordingMode.manual);
      expect(recorder.calls, [false]);
    });

    test('un error tampoco se muestra', () async {
      permissions.requestError = StateError('falló');

      bloc.add(
        ChangeWalkRecordingModeEvent(WalkRecordingMode.automatic, silent: true),
      );
      await settle();

      expect(states.whereType<WalkRecordingModeFailed>(), isEmpty);
      expect(states.last, isA<WalkRecordingModeLoaded>());
    });
  });

  group('toques repetidos', () {
    test('elegir el modo que ya está no hace nada', () async {
      bloc.add(ChangeWalkRecordingModeEvent(WalkRecordingMode.manual));
      await settle();

      expect(states, isEmpty);
      expect(recorder.calls, isEmpty);
    });

    test('un segundo toque mientras se piden permisos se ignora', () async {
      final release = Future<void>.delayed(const Duration(milliseconds: 40));
      permissions.gate = release;

      bloc.add(ChangeWalkRecordingModeEvent(WalkRecordingMode.automatic));
      await Future<void>.delayed(Duration.zero);
      bloc.add(ChangeWalkRecordingModeEvent(WalkRecordingMode.automatic));
      await release;
      await settle();

      expect(recorder.calls, [true], reason: 'una sola petición');
    });
  });

  group('abrir ajustes', () {
    test('abre los ajustes del permiso que faltó', () async {
      permissions.result =
          const AutoRecordingPermissionResult.alwaysLocationNeeded();
      bloc.add(ChangeWalkRecordingModeEvent(WalkRecordingMode.automatic));
      await settle();

      bloc.add(OpenWalkRecordingSettingsEvent());
      await settle();

      expect(permissions.opened, 1);
    });

    test('sin un permiso pendiente no abre nada', () async {
      bloc.add(OpenWalkRecordingSettingsEvent());
      await settle();

      expect(permissions.opened, 0);
    });
  });
}
