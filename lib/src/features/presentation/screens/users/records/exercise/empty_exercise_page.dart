import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/main_wrapper.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/svg_widget.dart';

class EmptyExercisePage extends StatelessWidget {
  // final String assetPath;
  // const EmptyExercisePage({super.key, required this.assetPath});
  const EmptyExercisePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // appBar: AppBar(
      //   centerTitle: true,
      //   title: CustomTextWidget(label: "Progreso", fontSize: context.fontsSize.headline, fontWeight: .w700,),
      //   backgroundColor: context.colors.surface,
      // ),

      backgroundColor: context.colors.background,
      body: Center(
        // UC-203: con scroll, para que el contenido (ahora con una línea más)
        // no se desborde en pantallas bajas. Si cabe, sigue centrado.
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(context.spacing.lg),
            child: Column(
              children: [
                SvgColorAsset(
                  assetPath: 'assets/images/athletes-training.svg',
                  size: 125,
                  color: context.colors.tertiary,
                ),
                SizedBox(height: context.spacing.xl),

                CustomTextWidget(
                  label:
                      '¡Realiza actividades físicas para llevar un progreso e historial!',
                  fontWeight: .w700,
                  fontSize: context.fontsSize.headline,
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: context.spacing.sm),

                // UC-203 (flujo alterno): mensaje exacto de la especificación.
                CustomTextWidget(
                  label: 'Agregue más registros para ver datos',
                  fontSize: context.fontsSize.body,
                  color: context.colors.textSecondary,
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: context.spacing.lg),

                CustomTextWidget(
                  icon: FontAwesomeIcons.pager,
                  labelPrefix: 'Resumen de actividad',
                  label:
                      'Mira la duración, ritmo y cadencia de la actividad realizada',
                  vertical: true,
                  stretch: true,
                  textAlign: TextAlign.start,
                ),
                SizedBox(height: context.spacing.md),

                CustomTextWidget(
                  icon: FontAwesomeIcons.route,
                  labelPrefix: 'Ruta recorrida',
                  label:
                      'Observa tu ruta tomada en la actividad y su distancia total',
                  vertical: true,
                  stretch: true,
                  textAlign: TextAlign.start,
                ),
                SizedBox(height: context.spacing.md),

                CustomTextWidget(
                  icon: FontAwesomeIcons.magnifyingGlassChart,
                  labelPrefix: 'Estadísticas',
                  label:
                      'Consulta estadísticas sobre tu actividad mediante gráficas',
                  vertical: true,
                  stretch: true,
                  textAlign: TextAlign.start,
                ),
                SizedBox(height: context.spacing.md),

                CustomTextWidget(
                  icon: FontAwesomeIcons.history,
                  labelPrefix: 'Historial completo',
                  label: 'Observa tu progreso total a lo largo del tiempo',
                  vertical: true,
                  stretch: true,
                  textAlign: TextAlign.start,
                ),
                SizedBox(height: context.spacing.xxl),

                SimpleButton(
                  label: 'Comenzar actividad',
                  sameColorAsBorder: true,
                  fontWeight: .w700,
                  color: context.colors.tertiary,
                  textColor: context.colors.textAlt,
                  fullWidth: true,
                  onPressed: () => Navigator.pop(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const MainWrapper(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
