import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/data/source/local/preferences/onboarding_store.dart';
import 'package:salud_ulv_app/src/core/models/user.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/onboarding_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/onboarding/onboarding_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/onboarding/onboarding_overlay.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/onboarding/onboarding_steps.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/glass_surface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/session_fakes.dart';

// ONBOARDING · la bienvenida que aparece tras registrarse: cuándo sale, cómo se
// recorre y que no vuelva a salir.

class _MemoryOnboarding implements IOnboardingRepo {
  _MemoryOnboarding([this.pending]);

  String? pending;

  @override
  Future<String?> loadPendingAccount() async => pending;
  @override
  Future<void> savePendingAccount(String email) async => pending = email;
  @override
  Future<void> clearPendingAccount() async => pending = null;
}

class _Users implements IUsersLocalRepo {
  _Users(this.email);

  final String email;

  @override
  Future<IUser?> getUser(String userUUID) async => User(
    userUUID: userUUID,
    userCode: '1',
    firstname: 'A',
    surname: 'B',
    lastname: 'C',
    email: email,
  );

  @override
  Future<void> delete(String uuid) async {}
}

OnboardingUseCase _useCase(
  IOnboardingRepo repo, {
  String email = 'nueva@ulv.edu.mx',
  String? token = 'token',
}) => OnboardingUseCase(
  repo,
  FakeUserSession(MemoryTokenStorage(token)),
  _Users(email),
);

Widget _app(
  IOnboardingRepo repo, {
  bool enabled = true,
  Brightness brightness = Brightness.light,
  VoidCallback? onBehindTap,
  String email = 'nueva@ulv.edu.mx',
}) {
  final dark = brightness == Brightness.dark;
  return MaterialApp(
    theme: ThemeData(
      brightness: brightness,
      extensions: [
        dark ? AppColors.dark : AppColors.light,
        AppSpacing.standard,
        AppFonts.standard,
        AppIconSizes.standard,
        dark ? AppShadows.dark : AppShadows.standard,
      ],
    ),
    home: OnboardingOverlay(
      useCase: _useCase(repo, email: email),
      enabled: enabled,
      child: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: TextButton(
            onPressed: onBehindTap ?? () {},
            child: const Text('pantalla de atrás'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('OnboardingUseCase', () {
    test('pendiente solo para la cuenta recién registrada', () async {
      final repo = _MemoryOnboarding('nueva@ulv.edu.mx');

      expect(await _useCase(repo).isPending(), isTrue);
      expect(await _useCase(repo, email: ' Nueva@ULV.edu.mx ').isPending(),
          isTrue);
      expect(await _useCase(repo, email: 'otra@ulv.edu.mx').isPending(),
          isFalse);
      expect(await _useCase(repo, token: null).isPending(), isFalse);
      expect(await _useCase(_MemoryOnboarding()).isPending(), isFalse);
    });

    test('al completar ya no queda pendiente (SharedPreferences)', () async {
      SharedPreferences.setMockInitialValues({});
      const store = OnboardingStore();
      await store.savePendingAccount('nueva@ulv.edu.mx');
      expect(await _useCase(store).isPending(), isTrue);

      await _useCase(store).complete();

      expect(await _useCase(store).isPending(), isFalse);
    });
  });

  group('OnboardingOverlay', () {
    testWidgets('recorre los pasos y "Comenzar" la cierra para siempre', (
      tester,
    ) async {
      final repo = _MemoryOnboarding('nueva@ulv.edu.mx');
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      expect(find.byType(GlassSurface), findsOneWidget);
      expect(find.text(onboardingSteps.first.title), findsOneWidget);
      expect(find.text('Atrás'), findsNothing);
      expect(find.textContaining('PASO'), findsNothing);

      for (var i = 1; i < onboardingSteps.length; i++) {
        await tester.tap(find.text('Siguiente'));
        await tester.pumpAndSettle();
        expect(find.text(onboardingSteps[i].title), findsOneWidget);
      }

      await tester.tap(find.text('Atrás'));
      await tester.pumpAndSettle();
      expect(
        find.text(onboardingSteps[onboardingSteps.length - 2].title),
        findsOneWidget,
      );
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Comenzar'));
      await tester.pumpAndSettle();

      expect(find.byType(GlassSurface), findsNothing);
      expect(repo.pending, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('"Omitir" la cierra y no deja tocar atrás mientras se ve', (
      tester,
    ) async {
      var taps = 0;
      final repo = _MemoryOnboarding('nueva@ulv.edu.mx');
      await tester.pumpWidget(_app(repo, onBehindTap: () => taps++));
      await tester.pumpAndSettle();

      await tester.tapAt(tester.getCenter(find.text('pantalla de atrás')));
      await tester.pumpAndSettle();
      expect(taps, 0);
      expect(find.text('Omitir'), findsOneWidget); // tocar fuera no la cierra

      await tester.tap(find.text('Omitir'));
      await tester.pumpAndSettle();
      expect(repo.pending, isNull);

      await tester.tap(find.text('pantalla de atrás'));
      expect(taps, 1);
    });

    testWidgets('"atrás" del sistema regresa un paso', (tester) async {
      await tester.pumpWidget(_app(_MemoryOnboarding('nueva@ulv.edu.mx')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text(onboardingSteps.first.title), findsOneWidget);
    });

    testWidgets('no sale para otra cuenta ni si está desactivada', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(_MemoryOnboarding('nueva@ulv.edu.mx'), email: 'otra@ulv.edu.mx'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Omitir'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(_MemoryOnboarding('nueva@ulv.edu.mx'), enabled: false),
      );
      await tester.pumpAndSettle();
      expect(find.text('Omitir'), findsNothing);
    });

    // CAMBIO (ver bienvenida otra vez).
    testWidgets('se puede volver a ver sin tocar la marca de pendiente', (
      tester,
    ) async {
      // La marca es de otra cuenta: repetirla no debe borrarla.
      final repo = _MemoryOnboarding('otra@ulv.edu.mx');
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      expect(find.text('Omitir'), findsNothing);

      Future<void> replay() async {
        showOnboardingReplay(
          tester.element(find.text('pantalla de atrás')),
          useCase: _useCase(repo),
        );
        await tester.pumpAndSettle();
        expect(find.text(onboardingSteps.first.title), findsOneWidget);
      }

      await replay();
      await tester.tap(find.text('Omitir'));
      await tester.pumpAndSettle();
      expect(find.byType(GlassSurface), findsNothing);

      // Otra vez, desde el primer paso, hasta "Comenzar".
      await replay();
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute(); // "atrás" regresa un paso
      await tester.pumpAndSettle();
      expect(find.text(onboardingSteps.first.title), findsOneWidget);

      for (var i = 1; i < onboardingSteps.length; i++) {
        await tester.tap(find.text('Siguiente'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Comenzar'));
      await tester.pumpAndSettle();

      expect(find.byType(GlassSurface), findsNothing);
      expect(find.text('pantalla de atrás'), findsOneWidget);
      expect(repo.pending, 'otra@ulv.edu.mx');
      expect(tester.takeException(), isNull);
    });

    testWidgets('cabe en una pantalla pequeña con letra grande (oscuro)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(
        _app(
          _MemoryOnboarding('nueva@ulv.edu.mx'),
          brightness: Brightness.dark,
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Siguiente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();

      expect(find.text(onboardingSteps[1].title), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
