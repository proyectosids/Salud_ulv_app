// FOTOS DEL PERFIL (archivo nuevo): elige una foto de la galería (sin cámara),
// igual que la imagen para compartir una actividad (ActivityImageService).

import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:salud_ulv_app/src/core/models/profile_photo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/profile_photo_repo.dart';

class ProfilePhotoPicker implements IProfilePhotoPicker {
  const ProfilePhotoPicker();

  @override
  Future<Uint8List?> pickFromGallery(ProfilePhotoKind kind) async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: kind.maxSide,
      maxHeight: kind.maxSide,
      imageQuality: 88,
      // Sin metadatos (ubicación, etc.) iOS no pide permiso de Fotos.
      requestFullMetadata: false,
    );
    return photo?.readAsBytes();
  }
}
