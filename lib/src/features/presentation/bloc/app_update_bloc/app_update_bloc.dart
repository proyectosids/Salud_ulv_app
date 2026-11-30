// AVISO DE ACTUALIZACIÓN · bloc (archivo nuevo).

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/app_update_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/app_update_bloc/app_update_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/app_update_bloc/app_update_state.dart';

class AppUpdateBloc extends Bloc<AppUpdateEvent, AppUpdateState> {
  AppUpdateBloc({required this.useCase}) : super(AppUpdateUnknown()) {
    on<CheckAppUpdateEvent>((event, emit) async {
      final update = await useCase.execute();
      if (update != null) emit(AppUpdateAvailable(update));
    });
  }

  final ICheckAppUpdateUseCase useCase;
}
