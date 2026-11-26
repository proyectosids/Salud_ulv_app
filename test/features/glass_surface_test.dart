import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/icon_sizes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/spacers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/glass_surface.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart';

// Fondo de cristal de las tarjetas y botones de la pantalla de tracking. Sus
// dos valores (kGlassOpacity y kGlassBlur) mandan en todo lo que sea cristal.

ThemeData _theme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return ThemeData(
    brightness: brightness,
    extensions: [
      dark ? AppColors.dark : AppColors.light,
      AppSpacing.standard,
      AppFonts.standard,
      AppIconSizes.standard,
      dark ? AppShadows.dark : AppShadows.standard,
    ],
  );
}

Widget _app(Widget child, {Brightness brightness = Brightness.light}) =>
    MaterialApp(
      theme: _theme(brightness),
      home: Scaffold(body: Center(child: child)),
    );

/// Las dos puntas del degradado de fondo (alfa arriba-izquierda y abajo-derecha).
({double top, double bottom}) _gradientAlphas(WidgetTester tester) {
  final decoration = tester
      .widgetList<Container>(
        find.descendant(
          of: find.byType(GlassSurface),
          matching: find.byType(Container),
        ),
      )
      .map((container) => container.decoration)
      .whereType<BoxDecoration>()
      .firstWhere((decoration) => decoration.gradient != null);
  final colors = (decoration.gradient! as LinearGradient).colors;
  return (top: colors.first.a, bottom: colors.last.a);
}

void main() {
  group('Valores ajustables', () {
    test('el cristal es bastante más transparente que antes (0.82)', () {
      expect(kGlassOpacity, lessThan(0.6));
      expect(kGlassOpacity, greaterThan(0.2)); // aún legible
      expect(kGlassBlur, greaterThan(14)); // más desenfoque que antes
    });
  });

  group('GlassSurface', () {
    testWidgets('usa kGlassOpacity y kGlassBlur por defecto', (tester) async {
      await tester.pumpWidget(
        _app(const GlassSurface(child: SizedBox(width: 80, height: 40))),
      );

      final alphas = _gradientAlphas(tester);
      expect(alphas.top, closeTo(kGlassOpacity + glassGradientSpread, 0.01));
      expect(alphas.bottom, closeTo(kGlassOpacity - glassGradientSpread, 0.01));

      final blur = tester.widget<BackdropFilter>(find.byType(BackdropFilter));
      expect(
        blur.filter,
        ImageFilter.blur(sigmaX: kGlassBlur, sigmaY: kGlassBlur),
      );
    });

    testWidgets('la opacidad y el desenfoque se pueden sobrescribir', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const GlassSurface(
            opacity: 0.3,
            blur: 4,
            child: SizedBox(width: 80, height: 40),
          ),
        ),
      );

      final alphas = _gradientAlphas(tester);
      expect(alphas.top, closeTo(0.3 + glassGradientSpread, 0.01));
      expect(alphas.bottom, closeTo(0.3 - glassGradientSpread, 0.01));
      expect(
        tester.widget<BackdropFilter>(find.byType(BackdropFilter)).filter,
        ImageFilter.blur(sigmaX: 4, sigmaY: 4),
      );
    });

    testWidgets('las opacidades extremas no se salen de 0 a 1', (tester) async {
      for (final opacity in [0.0, 1.0]) {
        await tester.pumpWidget(
          _app(
            GlassSurface(
              opacity: opacity,
              child: const SizedBox(width: 80, height: 40),
            ),
          ),
        );
        final alphas = _gradientAlphas(tester);
        expect(alphas.top, inInclusiveRange(0, 1), reason: '$opacity');
        expect(alphas.bottom, inInclusiveRange(0, 1), reason: '$opacity');
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('el contenido se ve y recibe toques', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          GlassSurface(
            child: TextButton(
              onPressed: () => taps++,
              child: const Text('Dentro'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Dentro'));

      expect(taps, 1);
    });

    testWidgets('la sombra no recibe toques ni se dibuja por dentro', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const GlassSurface(child: SizedBox(width: 80, height: 40))),
      );

      // La capa de sombra va ignorando toques.
      expect(
        find.descendant(
          of: find.byType(GlassSurface),
          matching: find.byType(IgnorePointer),
        ),
        findsWidgets,
      );
      // Y recorta el interior (de lo contrario se vería a través del cristal).
      expect(
        find.descendant(
          of: find.byType(GlassSurface),
          matching: find.byType(ClipPath),
        ),
        findsOneWidget,
      );
    });

    testWidgets('sin sombra no dibuja la capa de sombra', (tester) async {
      await tester.pumpWidget(
        _app(
          const GlassSurface(
            shadow: false,
            child: SizedBox(width: 80, height: 40),
          ),
        ),
      );

      expect(
        find.descendant(
          of: find.byType(GlassSurface),
          matching: find.byType(ClipPath),
        ),
        findsNothing,
      );
    });

    testWidgets('se dibuja en tema claro y oscuro', (tester) async {
      for (final brightness in Brightness.values) {
        await tester.pumpWidget(
          _app(
            const GlassSurface(child: SizedBox(width: 80, height: 40)),
            brightness: brightness,
          ),
        );
        expect(tester.takeException(), isNull, reason: '$brightness');
      }
    });
  });

  group('Botones del mapa en cristal', () {
    testWidgets('con glass usan GlassSurface; sin glass, no', (tester) async {
      Future<void> pump({required bool glass}) => tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MapActionButton(
                icon: Icons.my_location_rounded,
                onPressed: () {},
                glass: glass,
              ),
              MapStyleButton(
                selectedStyle: MapStyle.normal,
                onStyleChanged: (_) {},
                borderRadius: BorderRadius.circular(14),
                glass: glass,
              ),
            ],
          ),
        ),
      );

      await pump(glass: true);
      expect(find.byType(GlassSurface), findsNWidgets(2));

      await pump(glass: false);
      expect(find.byType(GlassSurface), findsNothing);
    });

    testWidgets('el botón de cristal sigue recibiendo toques', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          MapActionButton(
            icon: Icons.my_location_rounded,
            tooltip: 'Centrar',
            onPressed: () => taps++,
            glass: true,
          ),
        ),
      );

      await tester.tap(find.byTooltip('Centrar'));

      expect(taps, 1);
    });

    testWidgets('el botón de estilo circular de otras pantallas no cambia', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          MapStyleButton(
            selectedStyle: MapStyle.normal,
            onStyleChanged: (_) {},
            glass: true, // sin borderRadius se ignora: sigue siendo circular
          ),
        ),
      );

      expect(find.byType(GlassSurface), findsNothing);
    });
  });
}
