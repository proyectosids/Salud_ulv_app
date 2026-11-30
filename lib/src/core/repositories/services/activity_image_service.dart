// IMAGEN DE LA ACTIVIDAD · contrato (archivo nuevo)
//
// Lo que la pantalla de compartir pide al teléfono: elegir una foto de la
// galería, abrir el menú de compartir y guardar la imagen. La implementación
// está en features/services/activity_image_service.dart.

import 'dart:typed_data';
import 'dart:ui' show Rect;

abstract class IActivityImageService {
  /// Foto elegida de la galería (sin cámara); null si la persona no eligió.
  Future<Uint8List?> pickFromGallery();

  /// Abre el menú de compartir del teléfono con la imagen PNG. [origin] es de
  /// dónde sale el menú (lo necesita iPad).
  Future<void> share(Uint8List png, {Rect? origin});

  /// Guarda la imagen PNG en la galería. Lanza
  /// [ActivityImagePermissionException] si no se dio permiso.
  Future<void> saveToGallery(Uint8List png);
}

class ActivityImagePermissionException implements Exception {
  const ActivityImagePermissionException();
}
