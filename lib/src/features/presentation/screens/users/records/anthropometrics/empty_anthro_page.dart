
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/register_anthro_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/register_basic_anthro_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/svg_widget.dart';

class EmptyAnthroPage extends StatelessWidget {
  // final String assetPath;
  // const EmptyExercisePage({super.key, required this.assetPath});
  const EmptyAnthroPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // appBar: AppBar(
      //   centerTitle: true,
      //   title: CustomTextWidget(label: "Progreso", fontSize: context.fontsSize.headline, fontWeight: .w700,),
      //   backgroundColor: context.colors.surface,
      // ),

      backgroundColor: Colors.transparent,
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(context.spacing.lg),
          child: Column(
            children: [
              SvgColorAsset(
                assetPath: 'assets/images/personal-anthro.svg',
                size: 125,
                color: context.colors.tertiary,
              ),
              SizedBox(height: context.spacing.xl),

              CustomTextWidget(
                label:
                    '¡Lleva un historial y evaluación de tus datos antropométricos!',
                fontWeight: .w700,
                fontSize: context.fontsSize.headline,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: context.spacing.lg),

              CustomTextWidget(
                icon: FontAwesomeIcons.solidEye,
                labelPrefix: 'Observa tu progreso',
                label:
                    'Mira tu avance personal y tu trasnformación física',
                vertical: true,
                stretch: true,
                textAlign: TextAlign.start,
              ),
              SizedBox(height: context.spacing.md),

              CustomTextWidget(
                icon: FontAwesomeIcons.pagelines,
                labelPrefix: 'Obtén una evaluación',
                label:
                    'Consulta los resultados de tus datos según parámetros de salud',
                vertical: true,
                stretch: true,
                textAlign: TextAlign.start,
              ),
              SizedBox(height: context.spacing.md),

              CustomTextWidget(
                icon: FontAwesomeIcons.magnifyingGlassChart,
                labelPrefix: 'Gráficas',
                label:
                    'Observa visualmente tu progreso a lo largo del tiempo',
                vertical: true,
                stretch: true,
                textAlign: TextAlign.start,
              ),
              SizedBox(height: context.spacing.xxl),

              SimpleButton(
                label: 'Agregar datos',
                sameColorAsBorder: true,
                fontWeight: .w700,
                color: context.colors.tertiary,
                textColor: context.colors.textAlt,
                fullWidth: true,
                onPressed: () => Navigator.pushReplacement(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const RegisterBasicAnthroPage(),
                                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
