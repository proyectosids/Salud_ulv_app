// ONBOARDING · CONTENIDO DE LOS PASOS (archivo nuevo)
//
// AQUÍ se edita la información de cada paso. Para agregar o quitar un paso basta
// con agregar o quitar un elemento de [onboardingSteps]: las barras del stepper
// se ajustan solas.
//
// Las imágenes pueden ser .svg (se pintan con el color del tema) o cualquier
// otro formato (.webp, .png); deben estar en una carpeta declarada en
// pubspec.yaml.

class OnboardingStep {
  const OnboardingStep({
    required this.title,
    required this.description,
    required this.imageAsset,
  });

  final String title;
  final String description;
  final String imageAsset;
}

const List<OnboardingStep> onboardingSteps = [
  // Paso 1
  OnboardingStep(
    title: 'Bienvenido a Salud ULV',
    description: 'Tu espacio para cuidar tu salud y mantenerte activo.',
    imageAsset: 'assets/images/athletes-training.svg',
  ),
  // Paso 2
  OnboardingStep(
    title: 'Registra tu actividad',
    description:
        'Guarda tus caminatas, running y ciclismo con su ruta y estadísticas.',
    imageAsset: 'assets/images/persons/running_foot.webp',
  ),
  // Paso 3
  OnboardingStep(
    title: 'Sigue tu progreso',
    description:
        'Ponte metas de ejercicio y revisa la evolución de tus medidas '
        'corporales.',
    imageAsset: 'assets/images/personal-anthro.svg',
  ),
  // Paso 4
  OnboardingStep(
    title: 'Avanza en grupo',
    description: 'Participa en grupos y sigan el progreso juntos.',
    imageAsset: 'assets/images/groups_sharing.svg',
  ),
];
