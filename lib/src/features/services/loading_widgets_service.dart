// 1) pubspec.yaml
//
// dependencies:
//   skeletonizer: ^1.4.3   // (o la ultima version)
//
// 2) Importa este archivo donde lo necesites.

import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';

/// ---------------------------------------------------------------------------
/// CONFIGURACION GLOBAL (una sola vez en main.dart / MaterialApp)
/// ---------------------------------------------------------------------------
///
/// MaterialApp(
///   builder: (context, child) => AppSkeletonConfig(child: child!),
///   ...
/// )
///
/// Con esto TODOS los Skeletonizer de la app usan el mismo color y efecto.
class AppSkeletonConfig extends StatelessWidget {
  final Widget child;
  const AppSkeletonConfig({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final base = context.colors.surface;
    final highlight = Color.lerp(base, context.colors.textPrimary, 0.12)!;

    return SkeletonizerConfig(
      data: SkeletonizerConfigData(
        effect: ShimmerEffect(
          baseColor: base,
          highlightColor: highlight,
          duration: const Duration(milliseconds: 1400),
        ),
        containersColor: base,
        justifyMultiLineText: true,
        textBorderRadius: TextBoneBorderRadius.fromHeightFactor(0.5),
      ),
      child: child,
    );
  }
}

/// ---------------------------------------------------------------------------
/// WIDGET REUTILIZABLE
/// ---------------------------------------------------------------------------
///
/// Envuelve CUALQUIER widget real. Mientras `loading` sea true, el widget se
/// convierte automaticamente en un skeleton con shimmer (mismo layout, sin
/// escribir un placeholder aparte).
///
/// AppSkeleton(
///   loading: state is ExerciseLoading,
///   child: MiWidget(datos: datosFalsos),
/// )
class AppSkeleton extends StatelessWidget {
  final bool loading;
  final Widget child;

  const AppSkeleton({super.key, required this.loading, required this.child});

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(enabled: loading, child: child);
  }
}

/// ---------------------------------------------------------------------------
/// PLACEHOLDERS LISTOS (como la tarjeta de tu imagen 2)
/// ---------------------------------------------------------------------------

/// Tarjeta generica: dos barras de texto + un cuadro a la derecha.
/// Usala cuando no tienes un widget "real" que envolver.
class SkeletonCard extends StatelessWidget {
  final double height;
  const SkeletonCard({super.key, this.height = 90});

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      enabled: true,
      child: Container(
        height: height,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Bone.text(words: 2),
                  Bone.text(words: 4),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Bone.square(size: 36, borderRadius: BorderRadius.circular(10)),
          ],
        ),
      ),
    );
  }
}

/// Lista de tarjetas skeleton.
class SkeletonList extends StatelessWidget {
  final int count;
  final double itemHeight;
  final double spacing;

  const SkeletonList({
    super.key,
    this.count = 5,
    this.itemHeight = 90,
    this.spacing = 12,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(12),
      itemCount: count,
      separatorBuilder: (_, __) => SizedBox(height: spacing),
      itemBuilder: (_, __) => SkeletonCard(height: itemHeight),
    );
  }
}

/// ---------------------------------------------------------------------------
/// EJEMPLO: reemplazar el CircularProgressIndicator
/// ---------------------------------------------------------------------------
///
/// ANTES:
///   if (state is ExerciseLoading) {
///     return const Center(child: CircularProgressIndicator());
///   }
///
/// DESPUES (lista de tarjetas):
///   if (state is ExerciseLoading) {
///     return const SkeletonList();
///   }
///
/// DESPUES (usando tu propio widget con datos falsos, el mejor resultado):
///   return AppSkeleton(
///     loading: state is ExerciseLoading,
///     child: WalkSummaryCard(walk: state is ExerciseLoading ? Walk.fake() : realWalk),
///   );
///
/// Partes que NO quieres convertir en skeleton (ej. un boton o el mapa):
///   Skeleton.ignore(child: MiBoton())     // se queda tal cual
///   Skeleton.keep(child: MiWidget())      // se muestra normal, sin shimmer
///   Skeleton.leaf(child: MiWidget())      // todo el widget es un solo bloque