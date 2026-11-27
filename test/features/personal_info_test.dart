import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/personal_info.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/personal_info_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/profile/personal_info_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/personal_info_bloc/personal_info_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/personal_info_bloc/personal_info_event.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/personal_info_form.dart';

// UC-502: datos personales.

class _Local implements IPersonalInfoLocalRepo {
  _Local([this.info = const PersonalInfo()]);
  PersonalInfo info;

  @override
  Future<PersonalInfo> getPersonalInfo(String userUUID) async => info;

  @override
  Future<void> savePersonalInfo(String userUUID, PersonalInfo next) async =>
      info = next;
}

class _Remote implements IPersonalInfoRemoteRepo {
  PersonalInfo info = const PersonalInfo();
  bool offline = false;
  int saves = 0;

  @override
  Future<PersonalInfo> fetch() async {
    if (offline) throw Exception('offline');
    return info;
  }

  @override
  Future<void> save(PersonalInfo next) async {
    if (offline) throw Exception('offline');
    saves++;
    info = next;
  }
}

class _Session implements ICurrentUserSession {
  @override
  Future<String?> getCurrentUserUUID() async => 'user-1';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _openForm(WidgetTester tester, _Local local, _Remote remote) async {
  tester.view.physicalSize = const Size(360, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final bloc = PersonalInfoBloc(
    loadUseCase: LoadPersonalInfoUseCase(local, remote, _Session()),
    saveUseCase: SavePersonalInfoUseCase(local, remote, _Session()),
  )..add(LoadPersonalInfoEvent());
  addTearDown(bloc.close);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: BlocProvider.value(
          value: bloc,
          child: Builder(
            builder: (context) => TextButton(
              onPressed: () => showPersonalInfoDialog(context),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

void main() {
  final birth = DateTime(2000, 5, 17);

  group('guardar y cargar', () {
    test('si el servidor falla no se guarda en el teléfono', () async {
      final local = _Local();
      final remote = _Remote()..offline = true;

      await expectLater(
        SavePersonalInfoUseCase(local, remote, _Session()).execute(
          PersonalInfo(gender: 'female', dateOfBirth: birth),
        ),
        throwsException,
      );
      expect(local.info.gender, isNull);
      expect(local.info.dateOfBirth, isNull);
    });

    test('el sexo guardado solo en el teléfono se conserva y no se envía',
        () async {
      final local = _Local(const PersonalInfo(gender: 'female'));
      final remote = _Remote();

      final info =
          await LoadPersonalInfoUseCase(local, remote, _Session()).execute();

      expect(info.gender, 'female');
      expect(remote.saves, 0);
    });

    test('lo del servidor sustituye a lo local', () async {
      final local = _Local(const PersonalInfo(gender: 'female'));
      final remote = _Remote()
        ..info = PersonalInfo(gender: 'male', dateOfBirth: birth);

      await LoadPersonalInfoUseCase(local, remote, _Session()).execute();

      expect(local.info.gender, 'male');
      expect(local.info.dateOfBirth, birth);
    });

    test('sin conexión se muestra lo local', () async {
      final local = _Local(PersonalInfo(gender: 'male', dateOfBirth: birth));
      final remote = _Remote()..offline = true;

      final info =
          await LoadPersonalInfoUseCase(local, remote, _Session()).execute();

      expect(info.dateOfBirth, birth);
    });
  });

  test('solo avisa al cambiar un dato ya guardado', () {
    final saved = PersonalInfo(gender: 'male', dateOfBirth: birth);
    expect(const PersonalInfo().isChangedBy(saved), isFalse);
    expect(const PersonalInfo(gender: 'male').isChangedBy(saved), isFalse);
    expect(saved.isChangedBy(saved), isFalse);
    expect(
      saved.isChangedBy(PersonalInfo(gender: 'female', dateOfBirth: birth)),
      isTrue,
    );
    expect(
      saved.isChangedBy(
        PersonalInfo(gender: 'male', dateOfBirth: DateTime(2000, 5, 18)),
      ),
      isTrue,
    );
  });

  test('calcula la edad', () {
    expect(ageOn(birth, DateTime(2026, 5, 16)), 25);
    expect(ageOn(birth, DateTime(2026, 5, 17)), 26);
  });

  testWidgets('la primera vez exige los dos datos y guarda sin aviso',
      (tester) async {
    final remote = _Remote();
    await _openForm(tester, _Local(), remote);

    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Elige tu sexo'), findsOneWidget);
    expect(find.text('Elige tu fecha de nacimiento'), findsOneWidget);
    expect(remote.saves, 0);

    await tester.tap(find.text('Femenino'));
    await tester.tap(find.text('Seleccionar fecha'));
    await tester.pumpAndSettle();
    expect(find.text('Cancelar'), findsOneWidget);
    // Año, luego día (el calendario abre en enero).
    final year = DateTime.now().year - 20;
    await tester.tap(find.text('$year'));
    await tester.pumpAndSettle();
    expect(find.text('enero de $year'), findsOneWidget);
    await tester.tap(find.text('17'));
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(find.text('17 Enero $year'), findsOneWidget);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Cambiar datos personales'), findsNothing);
    expect(find.text('Datos personales'), findsNothing);
    expect(remote.info.gender, 'female');
    expect(remote.info.dateOfBirth, DateTime(year, 1, 17));
  });

  testWidgets('en pantalla chica y con letra grande no se desborda',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _openForm(tester, _Local(), _Remote());
    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Guardar'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('cambiar un dato guardado pide confirmación', (tester) async {
    final saved = PersonalInfo(gender: 'male', dateOfBirth: birth);
    final remote = _Remote()..info = saved;
    await _openForm(tester, _Local(), remote);

    await tester.tap(find.text('Femenino'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('sin motivo'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(remote.saves, 0);
    expect(find.text('Datos personales'), findsOneWidget);

    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cambiar'));
    await tester.pumpAndSettle();

    expect(remote.info.gender, 'female');
    expect(find.text('Datos personales'), findsNothing);
  });
}
