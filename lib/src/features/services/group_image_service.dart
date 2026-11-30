// UC-403 · IMAGEN DE LOS GRUPOS · implementación (archivo nuevo)
//
//  • Se guarda en el teléfono (path_provider) con la versión en el nombre: solo
//    se vuelve a descargar cuando cambia.
//  • Al llegar una versión nueva se borran las anteriores de ese grupo.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:salud_ulv_app/src/core/config/app_config.dart';
import 'package:salud_ulv_app/src/core/data/source/token/token_storage.dart';
import 'package:salud_ulv_app/src/core/models/group.dart';
import 'package:salud_ulv_app/src/core/repositories/services/group_image_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';

class GroupImageService implements IGroupImageRepo {
  GroupImageService({
    http.Client? client,
    ITokenStorageRepo? tokenStorage,
    Uri Function(String path)? apiUri,
    Future<Directory> Function()? directory,
  }) : _client = client ?? http.Client(),
       _tokenStorage = tokenStorage,
       _apiUri = apiUri ?? AppConfig.apiUri,
       _directory = directory ?? getApplicationSupportDirectory;

  final http.Client _client;
  final ITokenStorageRepo? _tokenStorage;
  final Uri Function(String path) _apiUri;
  final Future<Directory> Function() _directory;

  static const _timeout = Duration(seconds: 15);

  @override
  Future<Uint8List?> load(GroupImageRef image) async {
    try {
      final folder = Directory(p.join((await _directory()).path, 'group_images'));
      final prefix = '${image.kind.name}_${image.id}_';
      final file = File(p.join(folder.path, '$prefix${image.version}.jpg'));
      if (await file.exists()) return await file.readAsBytes();

      final bytes = await _download(image);
      if (bytes == null) return null;
      await _save(folder, file, prefix, bytes);
      return bytes;
    } catch (error) {
      debugPrint('Imagen del grupo: $error');
      return null;
    }
  }

  Future<Uint8List?> _download(GroupImageRef image) async {
    final token = (await (_tokenStorage ?? TokenStorage()).getUserToken())?.trim();
    if (token == null || token.isEmpty) return null;
    final response = await _client
        .get(
          _apiUri('/groups/images/${image.kind.name}/${image.id}'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(_timeout);
    return response.statusCode == 200 ? response.bodyBytes : null;
  }

  // Guardar es una mejora: si falla, la imagen ya descargada se muestra igual.
  Future<void> _save(Directory folder, File file, String prefix, Uint8List bytes) async {
    try {
      await folder.create(recursive: true);
      // Primero a un archivo aparte: una escritura a medias no queda como imagen.
      final partial = await File('${file.path}.tmp').writeAsBytes(bytes, flush: true);
      await partial.rename(file.path);
      await for (final other in folder.list()) {
        if (other is File && other.path != file.path && p.basename(other.path).startsWith(prefix)) {
          await other.delete();
        }
      }
    } catch (error) {
      debugPrint('No se guardó la imagen del grupo: $error');
    }
  }
}
