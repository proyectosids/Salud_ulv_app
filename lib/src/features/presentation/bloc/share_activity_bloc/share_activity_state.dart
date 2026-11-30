// COMPARTIR ACTIVIDAD · estado (archivo nuevo).
//
// CAMBIO: la persona elige el fondo predeterminado, puede volver a su foto
// ([usePhoto]) o poner el mapa como fondo ([useMap], con [mapStyle]).

import 'dart:typed_data';

import 'package:salud_ulv_app/src/core/models/map_style.dart';

/// Aviso para mostrar una sola vez (ver [ShareActivityState.noticeId]).
class ShareNotice {
  const ShareNotice(this.message, {this.isError = false});

  final String message;
  final bool isError;
}

class ShareActivityState {
  const ShareActivityState({
    required this.background,
    required this.message,
    this.photo,
    this.usePhoto = false,
    this.useMap = false,
    this.mapStyle = MapStyle.normal,
    this.busy = false,
    this.notice,
    this.noticeId = 0,
  });

  /// Fondo predeterminado (asset) elegido; se ve cuando no se usa [photo].
  final String background;

  /// Última foto elegida de la galería; se conserva para poder volver a ella.
  final Uint8List? photo;

  /// El fondo es [photo] y no [background].
  final bool usePhoto;

  /// El fondo es el mapa con la ruta, en lugar de una foto.
  final bool useMap;

  /// Tipo de mapa (siempre uno plano).
  final MapStyle mapStyle;

  /// Foto que se está usando de fondo; null si es un fondo predeterminado.
  Uint8List? get selectedPhoto => usePhoto ? photo : null;

  /// Frase motivadora.
  final String message;

  /// Hay una acción en curso: los botones no responden.
  final bool busy;

  final ShareNotice? notice;

  /// Cambia con cada aviso nuevo.
  final int noticeId;

  ShareActivityState copyWith({
    String? background,
    Uint8List? photo,
    bool? usePhoto,
    bool? useMap,
    MapStyle? mapStyle,
    bool? busy,
    ShareNotice? notice,
  }) {
    return ShareActivityState(
      background: background ?? this.background,
      message: message,
      photo: photo ?? this.photo,
      usePhoto: usePhoto ?? this.usePhoto,
      useMap: useMap ?? this.useMap,
      mapStyle: mapStyle ?? this.mapStyle,
      busy: busy ?? this.busy,
      notice: notice ?? this.notice,
      noticeId: notice == null ? noticeId : noticeId + 1,
    );
  }
}
