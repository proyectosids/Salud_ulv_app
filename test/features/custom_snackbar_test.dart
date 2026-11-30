import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';

// Aviso en forma de píldora (CustomSnackBar): iconos por tipo, botón, duración
// y legibilidad en todas las paletas.

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  late BuildContext screen;

  Future<void> open(WidgetTester tester, {ThemeData? theme}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light,
        // Sin animación entre temas: cada prueba mira el tema final.
        themeAnimationDuration: Duration.zero,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              screen = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('cada tipo lleva su icono', (tester) async {
    await open(tester);

    CustomSnackBar.showSuccess(screen, 'Listo');
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    CustomSnackBar.showError(screen, 'Falló');
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.priority_high_rounded), findsOneWidget);
    expect(find.byType(RotatedBox), findsNothing);

    CustomSnackBar.showInfo(screen, 'Dato');
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(RotatedBox),
        matching: find.byIcon(Icons.priority_high_rounded),
      ),
      findsOneWidget,
    );
  });

  testWidgets('sin botón se cierra solo', (tester) async {
    await open(tester);

    CustomSnackBar.showSuccess(screen, 'Registro guardado');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.text('Registro guardado'), findsNothing);
  });

  testWidgets('con botón permanece hasta tocarlo y ejecuta la acción', (
    tester,
  ) async {
    var pressed = 0;
    await open(tester);

    CustomSnackBar.showError(
      screen,
      'Sin permiso de ubicación',
      action: SnackBarAction(
        label: 'Abrir ajustes',
        onPressed: () => pressed++,
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text('Sin permiso de ubicación'), findsOneWidget);

    await tester.tap(find.text('Abrir ajustes'));
    await tester.pumpAndSettle();

    expect(pressed, 1);
    expect(find.text('Sin permiso de ubicación'), findsNothing);
  });

  testWidgets('un mensaje largo con botón cabe en una pantalla angosta', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester);

    CustomSnackBar.showError(
      screen,
      'Para registrar tu recorrido, permite el acceso a la ubicación en los '
      'ajustes del teléfono.',
      action: SnackBarAction(label: 'Abrir ajustes', onPressed: () {}),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('texto, icono y botón se leen en todas las paletas', (
    tester,
  ) async {
    for (final palette in AppPalette.values) {
      for (final brightness in Brightness.values) {
        final theme = brightness == Brightness.dark
            ? AppTheme.darkFor(palette)
            : AppTheme.lightFor(palette);
        await open(tester, theme: theme);

        for (final type in CustomSnackBarType.values) {
          final reason = '${palette.id} ${brightness.name} ${type.name}';
          CustomSnackBar.show(screen, message: reason, type: type);
          await tester.pumpAndSettle();

          final decorations = tester
              .widgetList<Container>(
                find.descendant(
                  of: find.byType(SnackBar),
                  matching: find.byType(Container),
                ),
              )
              .map((container) => container.decoration)
              .whereType<BoxDecoration>()
              .toList();
          final background = decorations
              .firstWhere((d) => d.border != null)
              .color!;
          final circle = decorations
              .firstWhere((d) => d.shape == BoxShape.circle)
              .color!;
          final text = tester.widget<Text>(find.text(reason)).style!.color!;
          final icon = tester
              .widget<Icon>(
                find.descendant(
                  of: find.byType(SnackBar),
                  matching: find.byType(Icon),
                ),
              )
              .color!;

          expect(_contrast(text, background), greaterThanOrEqualTo(4.5),
              reason: 'texto: $reason');
          // El botón usa el mismo par que el círculo y su icono.
          expect(_contrast(icon, circle), greaterThanOrEqualTo(4.5),
              reason: 'icono y botón: $reason');
        }
        ScaffoldMessenger.of(screen).removeCurrentSnackBar();
        await tester.pumpAndSettle();
      }
    }
  });
}
