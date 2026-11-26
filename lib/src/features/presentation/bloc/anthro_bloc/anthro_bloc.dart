import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics_comparison.dart';
// UC-304: se agregó AnthroHistoryBloc (historial completo)
import 'package:salud_ulv_app/src/core/repositories/use-cases/anthropometric_usecase.dart';
// import 'package:salud_ulv_app/src/core/usecase/anthropometrics/get_bycode_admin_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/get_byfield_usecase.dart';
// import 'package:salud_ulv_app/src/core/usecase/anthropometrics/getall_admin_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_state.dart';

class SaveBasicAnthroBloc extends Bloc<AnthroEvent, AnthroState> {
  final ISaveAnthroUseCase saveAnthroUsecase;

  SaveBasicAnthroBloc({required this.saveAnthroUsecase})
    : super(AnthroInitial()) {
    on<SaveAnthroEvent>((event, emit) async {
      try {
        emit(AnthroLoading());
        await saveAnthroUsecase.saveBasics(event.data);
        emit(AnthroSaved());
      } catch (e) {
        emit(AnthroError("Error al guardar: $e"));
      }
    });
  }
}



// UC-005: antes llamaba a saveBasics (creaba un registro nuevo). Ahora
// actualiza el registro existente; `event.data.anthropometricID` lo identifica.
class SaveAdvancedAnthroBloc extends Bloc<AnthroEvent, AnthroState> {
  final ISaveAnthroUseCase saveAnthroUsecase;

  // CAMBIO (envío): se llama al guardar los datos avanzados, para enviarlos en
  // ese momento. No se espera: el guardado no depende de la red.
  final void Function()? onSaved;

  SaveAdvancedAnthroBloc({required this.saveAnthroUsecase, this.onSaved})
    : super(AnthroInitial()) {
    on<SaveAnthroEvent>((event, emit) async {
      // Evita un segundo guardado mientras el primero está en curso
      if (state is AnthroLoading) return;

      try {
        emit(AnthroLoading());
        await saveAnthroUsecase.saveAdvanced(event.data);
        onSaved?.call();
        emit(AnthroSaved());
      } catch (e) {
        // Flujo alterno: el registro no se modificó
        debugPrint('${e.runtimeType}: $e');
        emit(AnthroError(e.toString()));
      }
    });
  }
}

// UC-005: decide si se muestra la opción "agregar más datos antropométricos"
class CheckUpdatableAnthroBloc extends Bloc<AnthroEvent, AnthroState> {
  final ISaveAnthroUseCase saveAnthroUsecase;

  CheckUpdatableAnthroBloc({required this.saveAnthroUsecase})
    : super(AnthroInitial()) {
    on<AnthroCheckUpdatableEvent>((event, emit) async {
      try {
        final canUpdate = await saveAnthroUsecase.canUpdateAdvanced(
          event.anthropometricID,
        );
        emit(AnthroUpdatableChecked(canUpdate));
      } catch (e) {
        debugPrint('${e.runtimeType}: $e');
        emit(AnthroUpdatableChecked(false)); // ante error, no se ofrece
      }
    });
  }
}




class GetAnthroRecentBloc extends Bloc<AnthroEvent, AnthroState> {
  final IGetRecentAnthroUseCase getRecentAnthroUsecase;

  GetAnthroRecentBloc({required this.getRecentAnthroUsecase})
    : super(AnthroInitial()) {
    on<AnthroGetRecentEvent>(_getRecent);
  }

  Future<void> _getRecent(
    AnthroGetRecentEvent event,
    Emitter<AnthroState> emit,
  ) async {
    try {
      emit(AnthroLoading());
      final data = await getRecentAnthroUsecase.execute();
      emit(AnthroRecentLoaded(data));
    } catch (e) {
      emit(AnthroError("Couldn't get recent data"));
    }
  }
}

class GetAnthroAllBloc extends Bloc<AnthroEvent, AnthroState> {
  final IGetAllAnthroUseCase getallAnthroUsecase;

  GetAnthroAllBloc({required this.getallAnthroUsecase})
    : super(AnthroInitial()) {
    on<AnthroGetAllEvent>(_getAll);
  }

  Future<void> _getAll(
    AnthroGetAllEvent event,
    Emitter<AnthroState> emit,
  ) async {
    try {
      emit(AnthroLoading());
      final data = await getallAnthroUsecase.execute();
      emit(AnthroListLoaded(data));
    } catch (e) {
      emit(AnthroError("Couldn't get data $e"));
    }
  }
}

class GetAnthroByFieldBloc extends Bloc<AnthroEvent, AnthroState> {
  final GetByfieldAnthroUsecase getByfieldAnthroUsecase;

  GetAnthroByFieldBloc({required this.getByfieldAnthroUsecase})
    : super(AnthroInitial()) {
    on<AnthroGetByFieldEvent>(_getByField);
  }

  Future<void> _getByField(
    AnthroGetByFieldEvent event,
    Emitter<AnthroState> emit,
  ) async {
    try {
      emit(AnthroLoading());
      final data = await getByfieldAnthroUsecase.execute(event.field);
      emit(AnthroFieldListLoaded(data));
    } catch (e) {
      emit(AnthroError("Couldn't get recent data"));
    }
  }
}

class EvalRecentAnthroBloc extends Bloc<AnthroEvent, AnthroState> {
  final ICheckAnthroUseCase checkRecentAnthroUseCase;

  EvalRecentAnthroBloc({required this.checkRecentAnthroUseCase})
    : super(AnthroInitial()) {
    on<AnthroEvaluationEvent>((event, emit) async {
      try {
        emit(AnthroLoading());
        final (anthroRanges, anthroAlerts) = await checkRecentAnthroUseCase
            .execute(event.anthropometricID);
        debugPrint('ranges');
        debugPrint(anthroRanges.toString());
        debugPrint('alerts');
        debugPrint(anthroAlerts.toString());

        if(anthroRanges == null){
          emit(AnthroError('Error en la evaluación de datos'));
          return;
        }
        // CAMBIO (indicadores): registro sin datos avanzados, solo rangos
        if(anthroAlerts == null){
          emit(AnthroRangesLoaded(anthroRanges));
          return;
        }
        emit(AnthroEvaluated(anthroRanges, anthroAlerts));
      } catch (e) {
        debugPrint('${e.runtimeType}: $e');
        emit(AnthroError("Couldn't not evaluate data"));
      }
    });
  }
}

// UC-303: compara dos registros antropométricos.
// Estados: AnthroLoading → AnthroCompared (éxito) | AnthroError (fallo: no se
// compara nada).
class CompareAnthroBloc extends Bloc<AnthroEvent, AnthroState> {
  final ICompareAnthroUseCase compareAnthroUsecase;

  CompareAnthroBloc({required this.compareAnthroUsecase})
    : super(AnthroInitial()) {
    on<AnthroCompareEvent>((event, emit) async {
      // Evita una segunda comparación mientras la primera está en curso
      if (state is AnthroLoading) return;

      try {
        emit(AnthroLoading());
        final comparison = await compareAnthroUsecase.execute(
          event.firstAnthropometricID,
          event.secondAnthropometricID,
        );
        emit(AnthroCompared(comparison));
      } on AnthroComparisonException catch (e) {
        // Error de negocio: el mensaje ya está listo para el usuario
        emit(AnthroError(e.message));
      } catch (e) {
        debugPrint('${e.runtimeType}: $e');
        emit(AnthroError('No se pudieron comparar los registros'));
      }
    });
  }
}

// UC-304: historial completo. No emite AnthroLoading al cambiar de periodo
// cuando ya hay datos, para que la pantalla no parpadee.
class AnthroHistoryBloc extends Bloc<AnthroEvent, AnthroState> {
  final IGetAnthroHistoryUseCase historyUsecase;

  AnthroHistoryBloc({required this.historyUsecase}) : super(AnthroInitial()) {
    on<AnthroHistoryRequested>((event, emit) async {
      try {
        if (state is! AnthroHistoryLoaded) emit(AnthroLoading());
        emit(AnthroHistoryLoaded(await historyUsecase.execute(event.period)));
      } catch (e) {
        debugPrint('${e.runtimeType}: $e');
        emit(AnthroError('No se pudo consultar el historial'));
      }
    });
  }
}

// CAMBIO (envío): muestra el aviso de datos compartidos. El envío lo dispara
// anthro_sync_service (al abrir la app, a las 12 am y al guardar avanzados).
class AnthroSharedNoticeBloc extends Bloc<AnthroEvent, AnthroState> {
  final ITakeAnthroSharedNoticeUseCase takeNoticeUsecase;

  AnthroSharedNoticeBloc({required this.takeNoticeUsecase})
    : super(AnthroInitial()) {
    on<AnthroSharedNoticeRequested>((event, emit) async {
      try {
        if (await takeNoticeUsecase.execute()) emit(AnthroSent());
      } catch (e) {
        debugPrint('${e.runtimeType}: $e');
      }
    });
  }
}










// Admin

class AnthroGetAllAdminBloc extends Bloc<AnthroEvent, AnthroState> {
  final IGetAllAnthroUseCase getallAnthroAdminUsecase;

  AnthroGetAllAdminBloc({required this.getallAnthroAdminUsecase})
    : super(AnthroInitial()) {
    on<AnthroGetAllEvent>((event, emit) async {
      try {
        emit(AnthroLoading());
        final data = await getallAnthroAdminUsecase.execute();

        if (data == null) {
          emit(AnthroNotLoaded());
        } 
        else if (data.isEmpty){
          emit(AnthroEmpty());
        }
        else {
          emit(AnthroListLoaded(data));
        }
      } catch (e) {
        debugPrint('${e.runtimeType}: $e');
        emit(AnthroError("Error al consultar datos antropometricos"));
      }
    });
  }
}

// class AnthroGetByUserCodeBloc extends Bloc<AnthroEvent, AnthroState> {
//   final IGetByUserCodeAdminUseCase getByUserCodeUsecase;

//   AnthroGetByUserCodeBloc({required this.getByUserCodeUsecase})
//     : super(AnthroInitial()) {
//     on<AnthroGetByUserCodeEvent>(_getByCode);
//   }

//   Future<void> _getByCode(
//     AnthroGetByUserCodeEvent event,
//     Emitter<AnthroState> emit,
//   ) async {
//     try {
//       emit(AnthroLoading());
//       final data = await getByUserCodeUsecase.execute(event.userCode);
//       emit(AnthroListLoaded(data));
//     } catch (e) {
//       emit(AnthroError("Couldn't get data"));
//     }
//   }
// }

// class AnthroGetDataAdminBloc extends Bloc<AnthroEvent, AnthroState> {
//   final GetallAnthroAdminUsecase getallAnthroUsecase;
//   final GetByUserCodeUsecase getByUserCodeUsecase;

//   AnthroGetDataAdminBloc({
//     required this.getByUserCodeUsecase,
//     required this.getallAnthroUsecase,
//   }) : super(AnthroInitial()) {
//     on<AnthroGetAllEvent>((event, emit) async {
//       try {
//         emit(AnthroLoading());
//         final data = await getallAnthroUsecase.execute();
//         emit(AnthroListLoaded(data));
//       } catch (e) {
//         emit(AnthroError("Couldn't get data"));
//       }
//     });

//     on<AnthroGetByUserCodeEvent>((event, emit) async {
//       try {
//         emit(AnthroLoading());
//         final data = await getByUserCodeUsecase.execute(event.userCode);
//         emit(AnthroListLoaded(data));
//       } catch (e) {
//         emit(AnthroError("Couldn't get data"));
//       }
//     });
//   }
// }
