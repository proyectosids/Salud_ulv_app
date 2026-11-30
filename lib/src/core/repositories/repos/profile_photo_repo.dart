// FOTOS DEL PERFIL (archivo nuevo): contratos para elegir y guardar las fotos.

import 'dart:typed_data';

import 'package:salud_ulv_app/src/core/models/profile_photo.dart';

abstract class IProfilePhotoRepo {
  Future<ProfilePhotos> load(String userUUID);

  /// Guarda la foto y reemplaza la anterior del mismo tipo.
  Future<void> save(String userUUID, ProfilePhotoKind kind, Uint8List bytes);

  Future<void> remove(String userUUID, ProfilePhotoKind kind);

  Future<void> removeAll(String userUUID);
}

abstract class IProfilePhotoPicker {
  /// null si la persona cancela.
  Future<Uint8List?> pickFromGallery(ProfilePhotoKind kind);
}
