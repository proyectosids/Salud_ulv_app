// FOTOS DEL PERFIL · BLOC (archivo nuevo)

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/profile_photo.dart';
import 'package:salud_ulv_app/src/core/usecase/profile/profile_photo_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_photo_bloc/profile_photo_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_photo_bloc/profile_photo_state.dart';

class ProfilePhotoBloc extends Bloc<ProfilePhotoEvent, ProfilePhotoState> {
  ProfilePhotoBloc({required ProfilePhotoUseCase useCase})
    : super(const ProfilePhotoReady(ProfilePhotos())) {
    on<ClearProfilePhotosEvent>(
      (event, emit) => emit(const ProfilePhotoReady(ProfilePhotos())),
    );

    on<LoadProfilePhotosEvent>((event, emit) async {
      // Lo que se está guardando ya emitirá las fotos al terminar.
      if (state is ProfilePhotoSaving) return;
      try {
        emit(ProfilePhotoReady(await useCase.load()));
      } catch (error) {
        // Sin fotos se ven las iniciales y el fondo de la paleta (y nunca las
        // de la cuenta anterior).
        debugPrint('No se pudieron leer las fotos del perfil: $error');
        emit(const ProfilePhotoReady(ProfilePhotos()));
      }
    });

    on<ChangeProfilePhotoEvent>((event, emit) async {
      // Una galería a la vez: image_picker falla si ya hay una abierta.
      if (state is ProfilePhotoSaving) return;
      final current = state.photos;
      emit(ProfilePhotoSaving(current, event.kind));
      try {
        final photos = await useCase.change(event.kind);
        emit(ProfilePhotoReady(photos ?? current));
      } catch (error) {
        debugPrint('No se pudo guardar la foto: $error');
        emit(ProfilePhotoFailed(current, 'No se pudo guardar la foto'));
      }
    });

    on<RemoveProfilePhotoEvent>((event, emit) async {
      final current = state.photos;
      try {
        emit(ProfilePhotoReady(await useCase.remove(event.kind)));
      } catch (error) {
        debugPrint('No se pudo quitar la foto: $error');
        emit(ProfilePhotoFailed(current, 'No se pudo quitar la foto'));
      }
    });
  }
}
