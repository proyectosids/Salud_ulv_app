import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_preferences_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/auto_recording_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/walk_recording_mode_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_event.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/walk_recording_mode_section.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/settings_tiles.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';

// UC-202 · Fase 2: sección "Ejercicios" del Perfil. Se prueba con un caso de uso
// de dependencias falsas: la pantalla, el bloc y el flujo de permisos son los
// reales.

class _Preferences implements IExercisePreferencesRepo {
  WalkRecordingMode mode = WalkRecordingMode.manual;

  @override
  Future<WalkRecordingMode> loadWalkRecordingMode() async => mode;

  @override
  Future<void> saveWalkRecordingMode(WalkRecordingMode value) async {
    mode = value;
  }
}

class _Permissions implements IAutoRecordingPermissionService {
  AutoRecordingPermissionResult result =
      const AutoRecordingPermissionResult.granted();
  int opened = 0;
  int requests = 0;

  @override
  Future<AutoRecordingPermissionResult> requestForAutomatic() async {
    requests++;
    return result;
  }

  @override
  Future<bool> openSettingsFor(AutoRecordingPermissionResult value) async {
    opened++;
    return true;
  }
}

class _Recorder implements IAutoRecordable {
  final calls = <bool>[];

  @override
  bool get automaticRecordingEnabled => calls.isNotEmpty && calls.last;

  @override
  Future<bool> setAutomaticRecording(bool enabled) async {
    calls.add(enabled);
    return true;
  }
}

// CAMBIO (listado uniforme): la fila muestra solo el modo; la descripción está
// en el diálogo donde se elige.
Finder _tile(String mode) => find.widgetWithText(SettingsTile, mode);

void main() {
  late _Preferences preferences;
  late _Permissions permissions;
  late _Recorder recorder;
  late WalkRecordingModeBloc bloc;

  setUp(() {
    preferences = _Preferences();
    permissions = _Permissions();
    recorder = _Recorder();
  });

  Future<void> pumpSection(WidgetTester tester) async {
    // El bloc se crea dentro de la prueba (no en setUp): así sus eventos corren
    // en la misma zona que tester.pump() y avanzan con ella.
    bloc = WalkRecordingModeBloc(
      useCase: WalkRecordingModeUseCase(
        preferences: preferences,
        permissions: permissions,
        recorder: recorder,
      ),
    );
    addTearDown(bloc.close);
    bloc.add(LoadWalkRecordingModeEvent());
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          extensions: const [
            AppColors.light,
            AppSpacing.standard,
            AppFonts.standard,
            AppIconSizes.standard,
            AppShadows.standard,
          ],
        ),
        home: Scaffold(
          body: BlocProvider<WalkRecordingModeBloc>.value(
            value: bloc,
            child: const SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: WalkRecordingModeSection(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> chooseMode(WidgetTester tester, String label) async {
    await tester.tap(find.text('Registro de caminatas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('muestra la sección Ejercicios con el modo manual por defecto', (
    tester,
  ) async {
    await pumpSection(tester);

    expect(find.text('Ejercicios'), findsOneWidget);
    expect(find.text('Registro de caminatas'), findsOneWidget);
    expect(
      _tile('Manual'),
      findsOneWidget,
    );
  });

  testWidgets('muestra el modo guardado al abrirse', (tester) async {
    preferences.mode = WalkRecordingMode.automatic;

    await pumpSection(tester);
    expect(_tile('Automático'), findsOneWidget);
  });

  testWidgets('el menú ofrece Manual y Automático', (tester) async {
    await pumpSection(tester);

    await tester.tap(find.text('Registro de caminatas'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(OptionTile, 'Manual'), findsOneWidget);
    expect(find.widgetWithText(OptionTile, 'Automático'), findsOneWidget);
  });

  group('elegir Automático', () {
    testWidgets('primero explica qué hará y qué permisos necesita', (
      tester,
    ) async {
      await pumpSection(tester);

      await chooseMode(tester, 'Automático');

      expect(find.text('Registro automático'), findsOneWidget);
      expect(find.textContaining('Actividad física'), findsOneWidget);
      expect(find.textContaining('«Siempre»'), findsOneWidget);
      expect(find.textContaining('00:00'), findsOneWidget);
      expect(find.text('Activar'), findsOneWidget);
      expect(permissions.requests, 0, reason: 'aún no se pidió nada');
    });

    testWidgets('si la persona cancela, no se pide nada ni cambia el modo', (
      tester,
    ) async {
      await pumpSection(tester);
      await chooseMode(tester, 'Automático');

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(permissions.requests, 0);
      expect(recorder.calls, isEmpty);
      expect(_tile('Manual'), findsOneWidget);
    });

    testWidgets('al aceptar, se pide, se activa y se confirma', (tester) async {
      await pumpSection(tester);
      await chooseMode(tester, 'Automático');

      await tester.tap(find.text('Activar'));
      await tester.pumpAndSettle();

      expect(permissions.requests, 1);
      expect(recorder.calls, [true]);
      expect(find.text('Registro automático activado'), findsOneWidget);
      expect(
        _tile('Automático'),
        findsOneWidget,
      );
    });

    testWidgets('si falta un permiso, lo explica y ofrece abrir los ajustes', (
      tester,
    ) async {
      permissions.result =
          const AutoRecordingPermissionResult.alwaysLocationNeeded();
      await pumpSection(tester);
      await chooseMode(tester, 'Automático');

      await tester.tap(find.text('Activar'));
      await tester.pumpAndSettle();

      expect(find.text('Falta un permiso'), findsOneWidget);
      expect(find.textContaining('«Siempre»'), findsOneWidget);
      expect(find.text('Abrir ajustes'), findsOneWidget);
      expect(_tile('Manual'), findsOneWidget);
      expect(recorder.calls, isEmpty);

      await tester.tap(find.text('Abrir ajustes'));
      await tester.pumpAndSettle();
      expect(permissions.opened, 1);
    });

    testWidgets('un permiso que no se puede corregir en ajustes solo informa', (
      tester,
    ) async {
      permissions.result = const AutoRecordingPermissionResult.basicDenied(
        ExercisePermissionResult.denied(ExercisePermissionIssue.locationDenied),
      );
      await pumpSection(tester);
      await chooseMode(tester, 'Automático');

      await tester.tap(find.text('Activar'));
      await tester.pumpAndSettle();

      expect(find.text('Falta un permiso'), findsOneWidget);
      expect(find.text('Abrir ajustes'), findsNothing);
    });
  });

  testWidgets('volver a Manual no pide confirmación ni permisos', (
    tester,
  ) async {
    preferences.mode = WalkRecordingMode.automatic;
    await pumpSection(tester);

    await chooseMode(tester, 'Manual');

    expect(permissions.requests, 0);
    expect(recorder.calls, [false]);
    expect(find.text('Registro manual activado'), findsOneWidget);
    expect(_tile('Manual'), findsOneWidget);
  });
}
