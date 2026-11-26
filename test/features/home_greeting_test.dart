import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/home_greeting.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/welcome_messages.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';

// Frases de bienvenida del Home.

void main() {
  test('hay 20 frases distintas', () {
    expect(welcomeMessages, hasLength(20));
    expect(welcomeMessages.toSet(), hasLength(20));
  });

  test('el azar puede elegir cualquiera de las frases', () {
    final random = Random(1);
    final picked = {
      for (var i = 0; i < 1000; i++) pickWelcomeMessage(random),
    };

    expect(picked, welcomeMessages.toSet());
  });

  test('la frase se mantiene durante la misma apertura', () {
    final first = sessionWelcomeMessage;

    expect(welcomeMessages, contains(first));
    expect(sessionWelcomeMessage, same(first));
  });

  testWidgets('la frase larga baja de línea sin desbordarse', (tester) async {
    final longest = welcomeMessages.reduce(
      (a, b) => a.length >= b.length ? a : b,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          extensions: const [
            AppColors.light,
            AppSpacing.standard,
            AppFonts.standard,
          ],
        ),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 200,
              child: HomeGreeting(
                firstName: 'Maximiliano',
                message: longest,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('¡Hola, Maximiliano!'), findsOneWidget);
    expect(find.text(longest), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
