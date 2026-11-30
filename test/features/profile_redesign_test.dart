import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/data/source/local/files/profile_photo_store.dart';
import 'package:salud_ulv_app/src/core/models/member.dart';
import 'package:salud_ulv_app/src/core/models/profile_photo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/profile_photo_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/profile/profile_photo_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_photo_bloc/profile_photo_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_photo_bloc/profile_photo_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_photo_bloc/profile_photo_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/about_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/profile_header_card.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/popups.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/profile_avatar.dart';

// Rediseño del perfil: fotos guardadas por cuenta, tarjeta, "Acerca de" y los
// diálogos (que se cortaban o se desbordaban).

ThemeData _theme() => ThemeData(
  extensions: [
    AppPalette.original.light,
    AppSpacing.standard,
    AppFonts.standard,
    AppIconSizes.standard,
    AppShadows.standard,
  ],
);

/// Pantalla chica y, opcionalmente, letra grande y teclado abierto.
Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  double textScale = 1,
  double keyboard = 0,
}) async {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: _theme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ),
  );
}

class _Picker implements IProfilePhotoPicker {
  Uint8List? next;

  @override
  Future<Uint8List?> pickFromGallery(ProfilePhotoKind kind) async => next;
}

class _Session implements ICurrentUserSession {
  String? userUUID = 'user-a';

  @override
  Future<String?> getCurrentUserUUID() async => userUUID;

  @override
  ITokenRepo get tokenRepo => throw UnimplementedError();

  @override
  ITokenStorageRepo get tokenStorageRepo => throw UnimplementedError();
}

void main() {
  group('fotos del perfil', () {
    late Directory root;
    late ProfilePhotoStore store;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('profile_photos_test');
      store = ProfilePhotoStore(rootDirectory: () async => root);
    });

    tearDown(() => root.delete(recursive: true));

    test('cada cuenta tiene las suyas y la nueva reemplaza a la anterior',
        () async {
      await store.save('a', ProfilePhotoKind.avatar, Uint8List.fromList([1]));
      final first = (await store.load('a')).avatarPath!;
      await store.save('a', ProfilePhotoKind.avatar, Uint8List.fromList([2]));
      final photos = await store.load('a');

      expect(photos.avatarPath, isNot(first));
      expect(File(first).existsSync(), isFalse);
      expect(File(photos.avatarPath!).readAsBytesSync(), [2]);
      expect(photos.coverPath, isNull);
      expect((await store.load('b')).avatarPath, isNull);
    });

    test('quitar una no toca la otra; borrar la cuenta quita todas', () async {
      for (final kind in ProfilePhotoKind.values) {
        await store.save('a', kind, Uint8List.fromList([1]));
      }

      await store.remove('a', ProfilePhotoKind.cover);
      expect((await store.load('a')).coverPath, isNull);
      expect((await store.load('a')).avatarPath, isNotNull);

      await store.removeAll('a');
      expect((await store.load('a')).avatarPath, isNull);
    });

    test('el bloc guarda la elegida, ignora cancelar y avisa si falla',
        () async {
      final picker = _Picker();
      final session = _Session();
      final bloc = ProfilePhotoBloc(
        useCase: ProfilePhotoUseCase(store, picker, session),
      );
      addTearDown(bloc.close);

      Future<ProfilePhotoState> send(ProfilePhotoEvent event) async {
        final done = bloc.stream.firstWhere((s) => s is! ProfilePhotoSaving);
        bloc.add(event);
        return done;
      }

      picker.next = Uint8List.fromList([7]);
      var state = await send(
        const ChangeProfilePhotoEvent(ProfilePhotoKind.cover),
      );
      expect(state.photos.coverPath, isNotNull);

      picker.next = null; // cancelar
      state = await send(
        const ChangeProfilePhotoEvent(ProfilePhotoKind.cover),
      );
      expect(state, isA<ProfilePhotoReady>());
      expect(state.photos.coverPath, isNotNull);

      session.userUUID = null;
      state = await send(
        const RemoveProfilePhotoEvent(ProfilePhotoKind.cover),
      );
      expect(state, isA<ProfilePhotoFailed>());
      expect(state.photos.coverPath, isNotNull);

      // Sin sesión, recargar no deja a la vista las de la cuenta anterior.
      state = await send(const LoadProfilePhotosEvent());
      expect(state.photos.coverPath, isNull);
    });
  });

  testWidgets('el avatar sin foto muestra las iniciales', (tester) async {
    await _pump(
      tester,
      const ProfileAvatar(path: null, size: 52, fallback: Text('AL')),
    );

    expect(find.text('AL'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('la tarjeta cabe en pantalla chica con letra grande', (
    tester,
  ) async {
    ProfilePhotoKind? edited;
    await _pump(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: ProfileHeaderCard(
            member: Member(
              userCode: '221045678901',
              firstname: 'Maximiliano',
              surname: 'Hernández',
              lastname: 'Villanueva',
              email: 'maximiliano.hernandez.villanueva@ejemplo.mx',
              gender: 'male',
              dateOfBirth: DateTime(2004, 9, 14),
              createdAt: DateTime(2025, 8, 1),
            ),
            photos: const ProfilePhotos(),
            onEditPhoto: (kind) => edited = kind,
          ),
        ),
      ),
      textScale: 1.6,
    );

    expect(tester.takeException(), isNull);
    expect(find.text('14 Septiembre 2004'), findsOneWidget);
    expect(find.text('Ago 2025'), findsOneWidget);

    await tester.tap(find.byTooltip('Cambiar foto de fondo'));
    expect(edited, ProfilePhotoKind.cover);
    await tester.tap(find.bySemanticsLabel(RegExp('Cambiar foto de perfil')));
    expect(edited, ProfilePhotoKind.avatar);
  });

  testWidgets('Acerca de se recorre completa sin desbordarse', (tester) async {
    await _pump(tester, const AboutPage(), textScale: 1.6);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(find.text(developerName), 300);
    expect(find.text(collaboratorName), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un diálogo largo con teclado se desplaza y conserva botones', (
    tester,
  ) async {
    var accepted = false;
    await _pump(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => CustomDialog.show(
              context,
              title: 'Aviso',
              icon: Icons.info,
              showActions: true,
              onOkPressed: () => accepted = true,
              child: CustomTextWidget(
                label: List.filled(20, 'Texto largo del aviso.').join(' '),
                maxLines: null,
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
      textScale: 1.3,
      keyboard: 250,
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final text = tester.widget<Text>(
      find.descendant(
        of: find.byType(CustomTextWidget).last,
        matching: find.byType(Text),
      ),
    );
    expect(text.maxLines, isNull);
    expect(text.overflow, isNull);

    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(accepted, isTrue);
  });
}
