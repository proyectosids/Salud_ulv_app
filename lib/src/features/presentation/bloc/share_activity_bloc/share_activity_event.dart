// COMPARTIR ACTIVIDAD · eventos (archivo nuevo).
//
// CAMBIO: eventos para elegir un fondo predeterminado, volver a la foto propia,
// poner el mapa como fondo y cambiar su tipo.

import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:salud_ulv_app/src/core/models/map_style.dart';

abstract class ShareActivityEvent {
  const ShareActivityEvent();
}

/// Elegir una foto de la galería como fondo.
class PickShareBackgroundEvent extends ShareActivityEvent {
  const PickShareBackgroundEvent();
}

/// Usar uno de los fondos predeterminados.
class SelectShareBackgroundEvent extends ShareActivityEvent {
  const SelectShareBackgroundEvent(this.background);

  final String background;
}

/// Volver a la foto de la galería elegida antes.
class SelectSharePhotoEvent extends ShareActivityEvent {
  const SelectSharePhotoEvent();
}

/// Poner el mapa con la ruta como fondo.
class SelectShareMapEvent extends ShareActivityEvent {
  const SelectShareMapEvent();
}

/// Cambiar el tipo de mapa.
class ChangeShareMapStyleEvent extends ShareActivityEvent {
  const ChangeShareMapStyleEvent(this.style);

  final MapStyle style;
}

/// Compartir la imagen ya generada.
class ShareActivityImageEvent extends ShareActivityEvent {
  const ShareActivityImageEvent(this.png, {this.origin});

  final Uint8List png;
  final Rect? origin;
}

/// Guardar la imagen ya generada en la galería.
class DownloadActivityImageEvent extends ShareActivityEvent {
  const DownloadActivityImageEvent(this.png);

  final Uint8List png;
}
