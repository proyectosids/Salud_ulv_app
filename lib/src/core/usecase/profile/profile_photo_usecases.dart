// FOTOS DEL PERFIL (archivo nuevo): leer, cambiar y quitar las fotos de la
// cuenta que tiene la sesión.

import 'package:salud_ulv_app/src/core/models/profile_photo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/profile_photo_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';

class ProfilePhotoUseCase {
  const ProfilePhotoUseCase(this._repo, this._picker, this._session);

  final IProfilePhotoRepo _repo;
  final IProfilePhotoPicker _picker;
  final ICurrentUserSession _session;

  Future<String> _userUUID() async {
    final userUUID = await _session.getCurrentUserUUID();
    if (userUUID == null) throw StateError('No hay una sesión iniciada');
    return userUUID;
  }

  Future<ProfilePhotos> load() async => _repo.load(await _userUUID());

  /// Abre la galería y guarda la elegida. null si la persona cancela.
  Future<ProfilePhotos?> change(ProfilePhotoKind kind) async {
    final userUUID = await _userUUID();
    final bytes = await _picker.pickFromGallery(kind);
    if (bytes == null) return null;

    await _repo.save(userUUID, kind, bytes);
    return _repo.load(userUUID);
  }

  Future<ProfilePhotos> remove(ProfilePhotoKind kind) async {
    final userUUID = await _userUUID();
    await _repo.remove(userUUID, kind);
    return _repo.load(userUUID);
  }
}
