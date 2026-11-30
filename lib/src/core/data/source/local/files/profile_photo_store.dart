// FOTOS DEL PERFIL · ALMACÉN (archivo nuevo)
//
// Archivos en <documentos de la app>/profile_photos/<userUUID>/. No se guarda la
// ruta en ningún lado: se busca en la carpeta (en iOS la ruta de la app cambia
// al actualizar). El nombre lleva la hora para que Flutter no muestre desde su
// caché la foto anterior.

import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:salud_ulv_app/src/core/models/profile_photo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/profile_photo_repo.dart';

class ProfilePhotoStore implements IProfilePhotoRepo {
  const ProfilePhotoStore({this.rootDirectory});

  /// Para las pruebas; por defecto, los documentos de la app.
  final Future<Directory> Function()? rootDirectory;

  static const String _folder = 'profile_photos';

  Future<Directory> _userDirectory(String userUUID) async {
    final root = await (rootDirectory ?? getApplicationDocumentsDirectory)();
    return Directory(p.join(root.path, _folder, userUUID));
  }

  // Más reciente al final (la hora va en el nombre).
  Future<List<File>> _files(String userUUID, ProfilePhotoKind kind) async {
    final directory = await _userDirectory(userUUID);
    if (!await directory.exists()) return const [];

    final files = await directory
        .list()
        .where((entry) => p.basename(entry.path).startsWith('${kind.name}_'))
        .where((entry) => entry is File)
        .cast<File>()
        .toList();
    return files..sort((a, b) => a.path.compareTo(b.path));
  }

  @override
  Future<ProfilePhotos> load(String userUUID) async {
    final avatar = await _files(userUUID, ProfilePhotoKind.avatar);
    final cover = await _files(userUUID, ProfilePhotoKind.cover);

    return ProfilePhotos(
      avatarPath: avatar.isEmpty ? null : avatar.last.path,
      coverPath: cover.isEmpty ? null : cover.last.path,
    );
  }

  @override
  Future<void> save(
    String userUUID,
    ProfilePhotoKind kind,
    Uint8List bytes,
  ) async {
    final directory = await _userDirectory(userUUID);
    await directory.create(recursive: true);
    final previous = await _files(userUUID, kind);

    final stamp = DateTime.now().microsecondsSinceEpoch;
    final file = File(p.join(directory.path, '${kind.name}_$stamp.img'));
    await file.writeAsBytes(bytes, flush: true);

    // La anterior se borra al final: si algo falla, no se pierde.
    for (final old in previous) {
      if (old.path != file.path) await old.delete();
    }
  }

  @override
  Future<void> remove(String userUUID, ProfilePhotoKind kind) async {
    for (final file in await _files(userUUID, kind)) {
      await file.delete();
    }
  }

  @override
  Future<void> removeAll(String userUUID) async {
    final directory = await _userDirectory(userUUID);
    if (await directory.exists()) await directory.delete(recursive: true);
  }
}
