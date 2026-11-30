// ACERCA DE (Perfil > Información > Acerca de)
//
// Cuenta qué es la universidad, qué es la RMUPS, qué hace la aplicación, a
// quién beneficia y quiénes la hacen posible.
//
// ▶ LOS NOMBRES DE LOS CRÉDITOS SE PONEN AQUÍ ABAJO, en [collaboratorName] y
//   [developerName].

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/settings_tiles.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/soft_accents.dart';

// ─────────────────────────── CRÉDITOS (editar) ───────────────────────────
/// Nombre del colaborador principal.
const String collaboratorName = 'Dorancy Yailin Gonzalez Gonzalez';

/// Nombre del desarrollador.
const String developerName = 'Azai Jeffery Rodriguez Navarro';
// ──────────────────────────────────────────────────────────────────────────

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        title: CustomTextWidget(label: "Acerca de", fontSize: context.fontsSize.headline, fontWeight: .w700,),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            spacing.lg,
            spacing.sm,
            spacing.lg,
            spacing.xxl,
          ),
          child: Center(
            child: ConstrainedBox(
              // En pantallas anchas las líneas no se alargan demasiado.
              constraints: const BoxConstraints(maxWidth: 560),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Hero(),
                  _Section(
                    label: 'La universidad',
                    title: 'Universidad Linda Vista',
                    children: [
                      _Paragraph(
                        'La Universidad Linda Vista (ULV) es una institución '
                        'confesional ubicada en Pueblo Nuevo Solistahuacán, '
                        'Chiapas.',
                      ),
                    ],
                  ),
                  _Section(
                    label: 'La red',
                    title: 'Una universidad que promueve la salud',
                    children: [
                      _Paragraph(
                        'Formamos parte de la Red Mexicana de Universidades '
                        'Promotoras de la Salud (RMUPS), que reúne a '
                        'instituciones de educación superior públicas y '
                        'privadas dedicadas a la promoción de la salud.',
                      ),
                      _Paragraph(
                        'Desde ahí, el departamento de Salud ULV impulsa la '
                        'actividad física de su comunidad con el programa '
                        '«ULV en Acción».',
                      ),
                    ],
                  ),
                  _Section(
                    label: 'La aplicación',
                    title: 'Muévete y conoce cómo estás',
                    children: [
                      _Paragraph(
                        'Salud ULV fue desarrollada en la Escuela de '
                        'Ingeniería en Desarrollo de Software (IDS) para '
                        'acompañar tu proceso.',
                      ),
                      _Feature(
                        icon: Icons.directions_run_rounded,
                        title: 'Registra tu actividad',
                        text: 'Caminata, running y ciclismo.',
                      ),
                      _Feature(
                        icon: Icons.straighten_rounded,
                        title: 'Evalúa tus medidas',
                        text:
                            'Peso, estatura, IMC, índice cintura-cadera y más.',
                      ),
                      _Feature(
                        icon: Icons.insights_rounded,
                        title: 'Entiende tus resultados',
                        text:
                            'Ve si están por debajo o por encima de la '
                            'referencia validada.',
                      ),
                      _Note(
                        'Las evaluaciones físicas las realizan profesionales '
                        'de Salud ULV y Nutrición ULV con equipo especializado.',
                      ),
                    ],
                  ),
                  _Section(
                    label: 'A quién beneficia',
                    title: 'Nuestra comunidad',
                    children: [
                      _Paragraph(
                        'Empleados y estudiantes de la ULV con seguimiento '
                        'oficial del departamento de Salud Institucional.',
                      ),
                    ],
                  ),
                  _Section(
                    label: 'Créditos',
                    title: 'Quiénes la hacen posible',
                    children: [_Credits()],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final onHero = colors.readableOn(
      colors.tertiary,
      preferred: colors.textAlt,
      minContrast: 4.5,
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.xl,
      ),
      decoration: BoxDecoration(
        color: colors.tertiary,
        borderRadius: BorderRadius.circular(spacing.radiusLg),
      ),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            padding: EdgeInsets.all(spacing.sm),
            decoration: BoxDecoration(
              // El logo trae sus propios colores: va sobre fondo claro.
              color: Colors.white,
              borderRadius: BorderRadius.circular(spacing.radiusLg),
            ),
            child: Image.asset(
              'assets/logos/logoV2.png',
              semanticLabel: 'Logo de Salud ULV',
            ),
          ),
          SizedBox(height: spacing.md),
          Text(
            'Salud ULV',
            style: TextStyle(
              color: onHero,
              fontSize: context.fontsSize.display,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          Text(
            'Muevete, Midete, Cuidate, Adelante.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: onHero,
              fontSize: context.fontsSize.body,
              height: 1.4,
            ),
          ),
          SizedBox(height: spacing.md),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.xs,
            ),
            decoration: BoxDecoration(
              color: colors.primary,
              borderRadius: BorderRadius.circular(spacing.lg),
            ),
            child: Text(
              'Programa ULV en Acción',
              style: TextStyle(
                color: colors.readableOn(
                  colors.primary,
                  preferred: colors.onSecondary,
                  minContrast: 4.5,
                ),
                fontSize: context.fontsSize.details,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Antetítulo, título y contenido de un tema.
class _Section extends StatelessWidget {
  const _Section({
    required this.label,
    required this.title,
    required this.children,
  });

  final String label;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Padding(
      padding: EdgeInsets.only(top: spacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label.toUpperCase(),
            semanticsLabel: label,
            style: TextStyle(
              color: colors.softTitle,
              fontSize: context.fontsSize.details,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          SizedBox(height: spacing.xs),
          Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: context.fontsSize.headline,
                fontWeight: FontWeight.w700,
                height: 1.2,
                letterSpacing: -0.3,
              ),
            ),
          ),
          SizedBox(height: spacing.sm),
          ...children,
        ],
      ),
    );
  }
}

class _Paragraph extends StatelessWidget {
  const _Paragraph(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: context.spacing.sm),
    child: Text(
      text,
      style: TextStyle(
        color: context.colors.textPrimary,
        fontSize: context.fontsSize.body,
        height: 1.6,
      ),
    ),
  );
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Padding(
      padding: EdgeInsets.only(top: spacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SoftIcon(icon, size: 44),
          SizedBox(width: spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: context.fontsSize.body,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  text,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: context.fontsSize.caption,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Aclaración con una línea de color a la izquierda.
class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Container(
      margin: EdgeInsets.only(top: spacing.md),
      padding: EdgeInsets.only(left: spacing.md),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: colors.onPrimary, width: 3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: colors.textSecondary,
          fontSize: context.fontsSize.caption,
          height: 1.5,
        ),
      ),
    );
  }
}

class _Credits extends StatelessWidget {
  const _Credits();

  @override
  Widget build(BuildContext context) {
    return const SettingsGroup(
      children: [
        _Credit(
          icon: Icons.groups_rounded,
          name: collaboratorName,
          role: 'Colaborador principal',
        ),
        _Credit(
          icon: Icons.code_rounded,
          name: developerName,
          role: 'Desarrollador',
        ),
      ],
    );
  }
}

class _Credit extends StatelessWidget {
  const _Credit({required this.icon, required this.name, required this.role});

  final IconData icon;
  final String name;
  final String role;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: SoftIcon(icon),
    title: Text(
      name,
      style: TextStyle(
        color: context.colors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
    ),
    subtitle: Text(role),
  );
}
