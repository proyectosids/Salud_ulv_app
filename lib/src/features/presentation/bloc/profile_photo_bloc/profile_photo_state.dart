import 'package:salud_ulv_app/src/core/models/profile_photo.dart';

/// Todos los estados llevan las fotos vigentes: la tarjeta nunca parpadea.
sealed class ProfilePhotoState {
  const ProfilePhotoState(this.photos);

  final ProfilePhotos photos;
}

class ProfilePhotoReady extends ProfilePhotoState {
  const ProfilePhotoReady(super.photos);
}

class ProfilePhotoSaving extends ProfilePhotoState {
  const ProfilePhotoSaving(super.photos, this.kind);

  final ProfilePhotoKind kind;
}

class ProfilePhotoFailed extends ProfilePhotoState {
  const ProfilePhotoFailed(super.photos, this.message);

  final String message;
}
