import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_preferences_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/auto_recording_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/walk_recording_mode_usecase.dart';

// UC-202 · Fase 2: cambiar entre registro manual y automático. Los permisos se
// piden antes de guardar nada y, si la detección no se enciende, no queda
// guardado un modo que no está funcionando.

class _Preferences implements IExercisePreferencesRepo {
  WalkRecordingMode mode = WalkRecordingMode.manual;
  final saved = <WalkRecordingMode>[];

  @override
  Future<WalkRecordingMode> loadWalkRecordingMode() async => mode;

  @override
  Future<void> saveWalkRecordingMode(WalkRecordingMode value) async {
    saved.add(value);
    mode = value;
  }
}

class _Permissions implements IAutoRecordingPermissionService {
  AutoRecordingPermissionResult result =
      const AutoRecordingPermissionResult.granted();
  int requests = 0;
  AutoRecordingPermissionResult? openedFor;

  @override
  Future<AutoRecordingPermissionResult> requestForAutomatic() async {
    requests++;
    return result;
  }

  @override
  Future<bool> openSettingsFor(AutoRecordingPermissionResult value) async {
    openedFor = value;
    return true;
  }
}

class _Recorder implements IAutoRecordable {
  bool applies = true;
  final calls = <bool>[];
  bool _enabled = false;

  @override
  bool get automaticRecordingEnabled => _enabled;

  @override
  Future<bool> setAutomaticRecording(bool enabled) async {
    calls.add(enabled);
    if (applies) _enabled = enabled;
    return applies;
  }
}

void main() {
  late _Preferences preferences;
  late _Permissions permissions;
  late _Recorder recorder;
  late WalkRecordingModeUseCase useCase;

  setUp(() {
    preferences = _Preferences();
    permissions = _Permissions();
    recorder = _Recorder();
    useCase = WalkRecordingModeUseCase(
      preferences: preferences,
      permissions: permissions,
      recorder: recorder,
    );
  });

  test('current devuelve el modo guardado', () async {
    preferences.mode = WalkRecordingMode.automatic;

    expect(await useCase.current(), WalkRecordingMode.automatic);
  });

  group('activar el modo automático', () {
    test('con permisos: guarda, enciende la detección y confirma', () async {
      final change = await useCase.change(WalkRecordingMode.automatic);

      expect(change, isA<WalkRecordingChanged>());
      expect(
        (change as WalkRecordingChanged).mode,
        WalkRecordingMode.automatic,
      );
      expect(preferences.mode, WalkRecordingMode.automatic);
      expect(recorder.calls, [true]);
      expect(permissions.requests, 1);
    });

    test(
      'sin permisos: no cambia nada y devuelve el permiso que falta',
      () async {
        permissions.result =
            const AutoRecordingPermissionResult.alwaysLocationNeeded();

        final change = await useCase.change(WalkRecordingMode.automatic);

        expect(change, isA<WalkRecordingPermissionsMissing>());
        final missing = change as WalkRecordingPermissionsMissing;
        expect(missing.permission.alwaysLocationNeeded, isTrue);
        expect(
          preferences.saved,
          isEmpty,
          reason: 'los permisos van antes de guardar',
        );
        expect(recorder.calls, isEmpty);
      },
    );

    test('permiso básico denegado también se devuelve tal cual', () async {
      permissions.result = const AutoRecordingPermissionResult.basicDenied(
        ExercisePermissionResult.denied(
          ExercisePermissionIssue.activityRecognitionPermanentlyDenied,
        ),
      );

      final change = await useCase.change(WalkRecordingMode.automatic);

      final missing = change as WalkRecordingPermissionsMissing;
      expect(
        missing.permission.basic?.issue,
        ExercisePermissionIssue.activityRecognitionPermanentlyDenied,
      );
      expect(missing.permission.canOpenSettings, isTrue);
    });

    test(
      'si la detección no se enciende, se restaura el modo anterior',
      () async {
        recorder.applies = false;

        final change = await useCase.change(WalkRecordingMode.automatic);

        expect(change, isA<WalkRecordingFailed>());
        expect(preferences.mode, WalkRecordingMode.manual);
        // Se guardó antes de intentar (el servicio lo lee al arrancar) y se revirtió.
        expect(preferences.saved, [
          WalkRecordingMode.automatic,
          WalkRecordingMode.manual,
        ]);
      },
    );
  });

  group('volver a manual', () {
    setUp(() {
      preferences.mode = WalkRecordingMode.automatic;
    });

    test('guarda manual y apaga la detección', () async {
      final change = await useCase.change(WalkRecordingMode.manual);

      expect((change as WalkRecordingChanged).mode, WalkRecordingMode.manual);
      expect(preferences.mode, WalkRecordingMode.manual);
      expect(recorder.calls, [false]);
    });

    test('no pide ningún permiso', () async {
      await useCase.change(WalkRecordingMode.manual);

      expect(permissions.requests, 0);
    });

    test('aunque el servicio no responda, queda en manual', () async {
      recorder.applies = false;

      final change = await useCase.change(WalkRecordingMode.manual);

      expect(change, isA<WalkRecordingChanged>());
      expect(preferences.mode, WalkRecordingMode.manual);
    });
  });

  test('openSettingsFor abre los ajustes del permiso que faltó', () async {
    const missing = AutoRecordingPermissionResult.alwaysLocationNeeded();

    expect(await useCase.openSettingsFor(missing), isTrue);
    expect(permissions.openedFor, same(missing));
  });

  group('AutoRecordingPermissionResult', () {
    test('concedido no tiene aviso ni ajustes', () {
      const result = AutoRecordingPermissionResult.granted();

      expect(result.isGranted, isTrue);
      expect(result.canOpenSettings, isFalse);
      expect(result.message, isEmpty);
    });

    test('ubicación "siempre" explica qué elegir y permite abrir ajustes', () {
      const result = AutoRecordingPermissionResult.alwaysLocationNeeded();

      expect(result.isGranted, isFalse);
      expect(result.canOpenSettings, isTrue);
      expect(result.message, contains('«Siempre»'));
      expect(result.message, contains('Permitir todo el tiempo'));
    });

    test('un permiso básico conserva su mensaje y su regla de ajustes', () {
      const result = AutoRecordingPermissionResult.basicDenied(
        ExercisePermissionResult.denied(ExercisePermissionIssue.locationDenied),
      );

      expect(result.isGranted, isFalse);
      expect(result.message, contains('ubicación'));
      expect(result.canOpenSettings, isFalse);
    });
  });
}
