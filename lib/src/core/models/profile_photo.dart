// FOTOS DEL PERFIL (archivo nuevo): foto de perfil y foto de fondo. Se guardan
// solo en el teléfono, por cuenta.

enum ProfilePhotoKind {
  avatar,
  cover;

  /// Lado máximo, en píxeles, con el que se guarda la foto elegida.
  double get maxSide => this == ProfilePhotoKind.avatar ? 800 : 1600;
}

/// Rutas de las fotos guardadas; null si la persona no ha puesto una.
class ProfilePhotos {
  const ProfilePhotos({this.avatarPath, this.coverPath});

  final String? avatarPath;
  final String? coverPath;

  String? pathOf(ProfilePhotoKind kind) =>
      kind == ProfilePhotoKind.avatar ? avatarPath : coverPath;
}
