// IMAGEN DE LA ACTIVIDAD · implementación (archivo nuevo)
//
//  • image_picker: foto de la galería (sin cámara).
//  • share_plus + path_provider: menú de compartir con un archivo temporal.
//  • gal: guarda la imagen en la galería ("Descargar").

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:salud_ulv_app/src/core/repositories/services/activity_image_service.dart';
import 'package:share_plus/share_plus.dart';

class ActivityImageService implements IActivityImageService {
  const ActivityImageService();

  static const String _fileName = 'salud_ulv_actividad';

  // Una foto de cámara puede pesar decenas de MB; para el fondo sobra esto.
  static const double _maxPhotoSide = 2160;

  @override
  Future<Uint8List?> pickFromGallery() async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: _maxPhotoSide,
      maxHeight: _maxPhotoSide,
      imageQuality: 90,
      // Sin metadatos (ubicación, etc.) iOS no pide permiso de Fotos.
      requestFullMetadata: false,
    );
    return photo?.readAsBytes();
  }

  @override
  Future<void> share(Uint8List png, {Rect? origin}) async {
    final directory = await getTemporaryDirectory();
    final file = File(p.join(directory.path, '$_fileName.png'));
    await file.writeAsBytes(png, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        sharePositionOrigin: origin,
      ),
    );
  }

  @override
  Future<void> saveToGallery(Uint8List png) async {
    final allowed =
        await Gal.hasPermission() || await Gal.requestPermission();
    if (!allowed) throw const ActivityImagePermissionException();

    await Gal.putImageBytes(
      png,
      name: '${_fileName}_${DateTime.now().millisecondsSinceEpoch}',
    );
  }
}
