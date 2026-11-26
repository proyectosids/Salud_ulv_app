import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/data/source/local/preferences/exercise_preferences_store.dart';
import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Paquete interno de shared_preferences: aquí se usa solo para simular que otro
// isolate escribió en el almacén nativo sin pasar por esta copia en memoria.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

// UC-202 · Fase 2: el modo de registro de las caminatas se guarda en
// SharedPreferences y lo leen la app y el servicio en segundo plano.

void main() {
  const store = ExercisePreferencesStore();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('WalkRecordingMode', () {
    test('lo desconocido o ausente es manual', () {
      expect(WalkRecordingMode.fromName(null), WalkRecordingMode.manual);
      expect(WalkRecordingMode.fromName(''), WalkRecordingMode.manual);
      expect(WalkRecordingMode.fromName('otro'), WalkRecordingMode.manual);
    });

    test('reconoce sus dos valores', () {
      expect(WalkRecordingMode.fromName('manual'), WalkRecordingMode.manual);
      expect(
        WalkRecordingMode.fromName('automatic'),
        WalkRecordingMode.automatic,
      );
    });

    test('isAutomatic solo es cierto en automático', () {
      expect(WalkRecordingMode.automatic.isAutomatic, isTrue);
      expect(WalkRecordingMode.manual.isAutomatic, isFalse);
    });
  });

  group('ExercisePreferencesStore', () {
    test('sin nada guardado el modo es manual', () async {
      expect(await store.loadWalkRecordingMode(), WalkRecordingMode.manual);
    });

    test('guarda y lee el modo automático', () async {
      await store.saveWalkRecordingMode(WalkRecordingMode.automatic);

      expect(await store.loadWalkRecordingMode(), WalkRecordingMode.automatic);
    });

    test('volver a manual también se conserva', () async {
      await store.saveWalkRecordingMode(WalkRecordingMode.automatic);
      await store.saveWalkRecordingMode(WalkRecordingMode.manual);

      expect(await store.loadWalkRecordingMode(), WalkRecordingMode.manual);
    });

    test('un valor guardado que no se reconoce se lee como manual', () async {
      SharedPreferences.setMockInitialValues({
        ExercisePreferencesStore.walkRecordingModeKey: 'basura',
      });

      expect(await store.loadWalkRecordingMode(), WalkRecordingMode.manual);
    });

    test('lee el valor aunque otro isolate lo haya cambiado después', () async {
      // El servicio de Android carga SharedPreferences una vez y deja una copia en
      // memoria; la app (otro isolate) cambia el valor en el almacén nativo. Sin
      // reload() el servicio seguiría viendo el valor viejo.
      expect(await store.loadWalkRecordingMode(), WalkRecordingMode.manual);

      await SharedPreferencesStorePlatform.instance.setValue(
        'String',
        'flutter.${ExercisePreferencesStore.walkRecordingModeKey}',
        'automatic',
      );

      expect(await store.loadWalkRecordingMode(), WalkRecordingMode.automatic);
    });
  });
}
