import 'package:salud_ulv_app/src/core/models/profile_photo.dart';

sealed class ProfilePhotoEvent {
  const ProfilePhotoEvent();
}

class LoadProfilePhotosEvent extends ProfilePhotoEvent {
  const LoadProfilePhotosEvent();
}

/// Al cerrar sesión: deja de mostrar las fotos (los archivos se conservan).
class ClearProfilePhotosEvent extends ProfilePhotoEvent {
  const ClearProfilePhotosEvent();
}

class ChangeProfilePhotoEvent extends ProfilePhotoEvent {
  const ChangeProfilePhotoEvent(this.kind);

  final ProfilePhotoKind kind;
}

class RemoveProfilePhotoEvent extends ProfilePhotoEvent {
  const RemoveProfilePhotoEvent(this.kind);

  final ProfilePhotoKind kind;
}
