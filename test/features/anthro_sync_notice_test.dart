import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/anthropometric_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/anthro_sync_notice.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';

// Aviso "Datos antropométricos compartidos con Salud ULV": se muestra al abrir
// si hubo un envío con la app cerrada, y tras cada envío con la app abierta.

class _Notice implements ITakeAnthroSharedNoticeUseCase {
  bool pending = false;

  @override
  Future<bool> execute() async {
    final result = pending;
    pending = false;
    return result;
  }
}

void main() {
  late _Notice notice;
  late ValueNotifier<int> syncFinished;
  late int syncs;
  late BuildContext screen;

  setUp(() {
    notice = _Notice();
    syncFinished = ValueNotifier<int>(0);
    syncs = 0;
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AnthroSyncNotice(
          takeNoticeUsecase: notice,
          sync: () async => syncs++,
          syncFinished: syncFinished,
          child: Builder(
            builder: (context) {
              screen = context;
              return const Scaffold(body: SizedBox.expand());
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('al abrir pide el envío y muestra el aviso pendiente', (
    tester,
  ) async {
    notice.pending = true;

    await open(tester);

    expect(syncs, 1);
    expect(find.text(anthroSharedMessage), findsOneWidget);
  });

  testWidgets('sin envíos no muestra nada', (tester) async {
    await open(tester);

    expect(find.text(anthroSharedMessage), findsNothing);
  });

  testWidgets('muestra el aviso cuando termina un envío', (tester) async {
    await open(tester);

    notice.pending = true;
    syncFinished.value++;
    await tester.pumpAndSettle();

    expect(find.text(anthroSharedMessage), findsOneWidget);
  });

  testWidgets('no tapa el mensaje que ya está en pantalla', (tester) async {
    await open(tester);
    CustomSnackBar.showSuccess(screen, 'Registro guardado');
    await tester.pumpAndSettle();

    notice.pending = true;
    syncFinished.value++;
    await tester.pumpAndSettle();

    expect(find.text('Registro guardado'), findsOneWidget);
    expect(find.text(anthroSharedMessage), findsNothing);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.text(anthroSharedMessage), findsOneWidget);
  });
}
