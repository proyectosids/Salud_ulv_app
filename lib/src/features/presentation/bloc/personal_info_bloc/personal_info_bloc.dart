import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/personal_info_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/profile_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/personal_info_bloc/personal_info_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/personal_info_bloc/personal_info_state.dart';

// UC-502.
class PersonalInfoBloc extends Bloc<PersonalInfoEvent, PersonalInfoState> {
  final ILoadPersonalInfoUseCase loadUseCase;
  final ISavePersonalInfoUseCase saveUseCase;

  PersonalInfoBloc({required this.loadUseCase, required this.saveUseCase})
    : super(const PersonalInfoLoading()) {
    on<LoadPersonalInfoEvent>((event, emit) async {
      try {
        emit(PersonalInfoReady(await loadUseCase.execute()));
      } catch (e) {
        debugPrint('Loading personal info failed: $e');
        emit(PersonalInfoReady(state.info));
      }
    });

    on<SavePersonalInfoEvent>((event, emit) async {
      final previous = state.info;
      emit(PersonalInfoSaving(previous));
      try {
        await saveUseCase.execute(event.info);
        emit(PersonalInfoSaved(event.info));
      } on PersonalInfoRequestException catch (e) {
        emit(PersonalInfoSaveFailed(previous, e.message));
      } catch (e) {
        debugPrint('Saving personal info failed: $e');
        emit(
          PersonalInfoSaveFailed(
            previous,
            'Error al guardar. Revisa tu conexión e inténtalo de nuevo.',
          ),
        );
      }
    });
  }
}
