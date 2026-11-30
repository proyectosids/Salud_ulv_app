// COMPARTIR ACTIVIDAD · bloc de la pantalla de la imagen (archivo nuevo).
//
// Elige al azar la foto predeterminada y la frase al abrirse (se mantienen
// mientras la pantalla esté abierta) y pide al servicio la galería, compartir y
// descargar. La imagen en sí la genera la pantalla a partir de lo que muestra.
//
// CAMBIO: la persona puede elegir el fondo predeterminado, volver a su foto o
// poner el mapa como fondo. El tipo de mapa empieza en el de Perfil > Mapa (si
// es 3D, en su versión plana: el 3D no se puede dibujar en la imagen).

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/map_style.dart';
import 'package:salud_ulv_app/src/core/repositories/services/activity_image_service.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/share_activity_bloc/share_activity_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/share_activity_bloc/share_activity_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/share_backgrounds.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/share_messages.dart';

class ShareActivityBloc extends Bloc<ShareActivityEvent, ShareActivityState> {
  ShareActivityBloc({
    required this.imageService,
    Random? random,
    MapStyle mapStyle = MapStyle.normal,
  }) : super(_initialState(random ?? Random(), mapStyle)) {
    on<PickShareBackgroundEvent>(_onPick);
    on<SelectShareBackgroundEvent>(
      (event, emit) => emit(
        state.copyWith(
          background: event.background,
          usePhoto: false,
          useMap: false,
        ),
      ),
    );
    on<SelectSharePhotoEvent>((_, emit) {
      if (state.photo != null) {
        emit(state.copyWith(usePhoto: true, useMap: false));
      }
    });
    on<SelectShareMapEvent>((_, emit) => emit(state.copyWith(useMap: true)));
    on<ChangeShareMapStyleEvent>(
      (event, emit) => emit(state.copyWith(mapStyle: _flat(event.style))),
    );
    on<ShareActivityImageEvent>(_onShare);
    on<DownloadActivityImageEvent>(_onDownload);
  }

  final IActivityImageService imageService;

  static MapStyle _flat(MapStyle style) =>
      style.is3D ? style.flatFallback : style;

  static ShareActivityState _initialState(Random random, MapStyle mapStyle) =>
      ShareActivityState(
        background: pickShareBackground(random),
        message: pickShareMessage(random),
        mapStyle: _flat(mapStyle),
      );

  Future<void> _onPick(
    PickShareBackgroundEvent event,
    Emitter<ShareActivityState> emit,
  ) => _run(emit, 'No se pudo abrir la foto', () async {
    final photo = await imageService.pickFromGallery();
    if (photo != null) {
      emit(state.copyWith(photo: photo, usePhoto: true, useMap: false));
    }
    return null;
  });

  Future<void> _onShare(
    ShareActivityImageEvent event,
    Emitter<ShareActivityState> emit,
  ) => _run(emit, 'No se pudo compartir la imagen', () async {
    await imageService.share(event.png, origin: event.origin);
    return null;
  });

  Future<void> _onDownload(
    DownloadActivityImageEvent event,
    Emitter<ShareActivityState> emit,
  ) => _run(emit, 'No se pudo guardar la imagen', () async {
    await imageService.saveToGallery(event.png);
    return const ShareNotice('Imagen guardada en tu galería');
  });

  // Una acción a la vez; cualquier fallo termina en un aviso, nunca en error.
  Future<void> _run(
    Emitter<ShareActivityState> emit,
    String errorMessage,
    Future<ShareNotice?> Function() action,
  ) async {
    if (state.busy) return;
    emit(state.copyWith(busy: true));
    try {
      final notice = await action();
      emit(state.copyWith(busy: false, notice: notice));
    } on ActivityImagePermissionException {
      emit(
        state.copyWith(
          busy: false,
          notice: const ShareNotice(
            'Permite el acceso a tus fotos para guardar la imagen',
            isError: true,
          ),
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('$errorMessage: $error\n$stackTrace');
      emit(
        state.copyWith(
          busy: false,
          notice: ShareNotice(errorMessage, isError: true),
        ),
      );
    }
  }
}
