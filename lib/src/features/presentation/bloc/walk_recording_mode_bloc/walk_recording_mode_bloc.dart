// UC-202 · Fase 2: bloc del ajuste Perfil > Ejercicios > Registro de caminatas.
//
// La pantalla solo envía eventos y pinta estados; el caso de uso decide qué
// implica cada modo (permisos, preferencia, encender o apagar la detección).

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';
import 'package:salud_ulv_app/src/core/repositories/services/auto_recording_permission.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/walk_recording_mode_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_state.dart';

class WalkRecordingModeBloc
    extends Bloc<WalkRecordingModeEvent, WalkRecordingModeState> {
  WalkRecordingModeBloc({required this.useCase})
    : super(const WalkRecordingModeInitial()) {
    on<LoadWalkRecordingModeEvent>(_onLoad);
    on<ChangeWalkRecordingModeEvent>(_onChange);
    on<OpenWalkRecordingSettingsEvent>(_onOpenSettings);
  }

  final WalkRecordingModeUseCase useCase;

  /// Último permiso que faltó, para poder abrir sus ajustes.
  AutoRecordingPermissionResult? _missingPermission;

  Future<void> _onLoad(
    LoadWalkRecordingModeEvent event,
    Emitter<WalkRecordingModeState> emit,
  ) async {
    try {
      emit(WalkRecordingModeLoaded(mode: await useCase.current()));
    } catch (error) {
      debugPrint('Could not read the walk recording mode: $error');
      emit(const WalkRecordingModeLoaded(mode: WalkRecordingMode.manual));
    }
  }

  Future<void> _onChange(
    ChangeWalkRecordingModeEvent event,
    Emitter<WalkRecordingModeState> emit,
  ) async {
    // Un segundo toque mientras se pide un cambio no hace nada.
    if (state is WalkRecordingModeChanging) return;

    final current = state.mode;
    if (event.mode == current) return;

    emit(WalkRecordingModeChanging(mode: current, target: event.mode));

    try {
      final change = await useCase.change(event.mode);
      switch (change) {
        case WalkRecordingChanged(:final mode):
          _missingPermission = null;
          if (!event.silent) emit(WalkRecordingModeChanged(mode: mode));
          emit(WalkRecordingModeLoaded(mode: mode));
        case WalkRecordingPermissionsMissing(:final permission):
          _missingPermission = permission;
          if (!event.silent) {
            emit(
              WalkRecordingModePermissionsMissing(
                mode: current,
                message: permission.message,
                canOpenSettings: permission.canOpenSettings,
              ),
            );
          }
          emit(WalkRecordingModeLoaded(mode: current));
        case WalkRecordingFailed(:final message):
          if (!event.silent) {
            emit(WalkRecordingModeFailed(mode: current, message: message));
          }
          emit(WalkRecordingModeLoaded(mode: current));
      }
    } catch (error, stackTrace) {
      debugPrint('Walk recording mode change failed: $error\n$stackTrace');
      if (!event.silent) {
        emit(
          WalkRecordingModeFailed(
            mode: current,
            message:
                'No se pudo cambiar el modo de registro. Inténtalo de nuevo.',
          ),
        );
      }
      emit(WalkRecordingModeLoaded(mode: current));
    }
  }

  Future<void> _onOpenSettings(
    OpenWalkRecordingSettingsEvent event,
    Emitter<WalkRecordingModeState> emit,
  ) async {
    final permission = _missingPermission;
    if (permission == null || !permission.canOpenSettings) return;
    await useCase.openSettingsFor(permission);
  }
}
