import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/svg_widget.dart';

// UC-401 (archivo nuevo): lo que ve quien todavía no está en ningún grupo.
// Sigue el diseño de EmptyExercisePage.
class EmptyGroupPage extends StatelessWidget {
  const EmptyGroupPage({
    super.key,
    required this.onJoinGroup,
    required this.onJoinActivityGroup,
  });

  final VoidCallback onJoinGroup;
  final VoidCallback onJoinActivityGroup;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      // CAMBIO: permite jalar para recargar aunque el contenido quepa.
      physics: const AlwaysScrollableScrollPhysics(),
      child: Padding(
        padding: EdgeInsets.all(context.spacing.md),
        child: Column(
          children: [
            CustomTextWidget(
              label: '¡Únete a un grupo y suma actividad física en equipo!',
              fontWeight: .w700,
              fontSize: context.fontsSize.title,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: context.spacing.xl),

            SvgColorAsset(
              assetPath: 'assets/images/groups_sharing.svg',
              size: 125,
              color: context.colors.tertiary,
            ),
            SizedBox(height: context.spacing.xl),

            CustomTextWidget(
              icon: FontAwesomeIcons.peopleGroup,
              labelPrefix: 'Tu grupo ULV',
              label: 'Regístrate en tu área de trabajo o en tu escuela',
              vertical: true,
              stretch: true,
              textAlign: TextAlign.start,
            ),
            SizedBox(height: context.spacing.md),

            CustomTextWidget(
              icon: FontAwesomeIcons.personRunning,
              labelPrefix: 'Grupo de actividad',
              label:
                  'Corre, camina o pedalea con estudiantes y empleados de la universidad',
              vertical: true,
              stretch: true,
              textAlign: TextAlign.start,
            ),
            SizedBox(height: context.spacing.md),

            CustomTextWidget(
              icon: FontAwesomeIcons.shoePrints,
              labelPrefix: 'Avance del equipo',
              label: 'Mira los pasos y kilómetros de cada integrante en la semana',
              vertical: true,
              stretch: true,
              textAlign: TextAlign.start,
            ),
            SizedBox(height: context.spacing.xxl),

            SimpleButton(
              label: 'Unirme a mi grupo ULV',
              sameColorAsBorder: true,
              fontWeight: .w700,
              color: context.colors.tertiary,
              textColor: context.colors.textAlt,
              fullWidth: true,
              onPressed: onJoinGroup,
            ),
            SizedBox(height: context.spacing.sm),
            SimpleButton(
              label: 'Unirme a grupo de actividad',
              fontWeight: .w700,
              color: context.colors.surface,
              textColor: context.colors.textPrimary,
              fullWidth: true,
              onPressed: onJoinActivityGroup,
            ),
          ],
        ),
      ),
    );
  }
}
