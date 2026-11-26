// MAPA PREDETERMINADO · bloc del ajuste Perfil > Mapa (archivo nuevo).
//
// Un solo bloc para toda la app (se crea en main.dart): Perfil lo cambia y la
// pantalla de actividades y la de ruta recorrida lo leen para saber con qué
// mapa abrir. Esas pantallas lo piden con las ayudas de
// shared/helpers/map_preference_helpers.dart, que no fallan si el bloc no está
// (por ejemplo en pruebas).
//
// El estilo solo cambia si se pudo guardar: si falla, el bloc avisa y deja el
// anterior, así lo que se ve y lo guardado no se contradicen.

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/map_style.dart';
import 'package:salud_ulv_app/src/core/usecase/map/map_style_preference_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_state.dart';

class MapPreferenceBloc extends Bloc<MapPreferenceEvent, MapPreferenceState> {
  MapPreferenceBloc({required this.useCase})
    : super(const MapPreferenceInitial()) {
    on<LoadMapPreferenceEvent>(_onLoad);
    on<ChangeMapPreferenceEvent>(_onChange);
  }

  final MapStylePreferenceUseCase useCase;

  // Un segundo cambio mientras se guarda el primero no hace nada.
  bool _saving = false;

  Future<void> _onLoad(
    LoadMapPreferenceEvent event,
    Emitter<MapPreferenceState> emit,
  ) async {
    try {
      emit(MapPreferenceLoaded(style: await useCase.current()));
    } catch (error) {
      // Una preferencia ilegible nunca debe impedir abrir un mapa.
      debugPrint('No se pudo leer el mapa predeterminado: $error');
      emit(const MapPreferenceLoaded(style: MapStyle.normal));
    }
  }

  Future<void> _onChange(
    ChangeMapPreferenceEvent event,
    Emitter<MapPreferenceState> emit,
  ) async {
    if (_saving) return;

    final previous = state.style;
    if (event.style == previous) return;

    _saving = true;
    try {
      await useCase.change(event.style);
      emit(MapPreferenceChanged(style: event.style));
      emit(MapPreferenceLoaded(style: event.style));
    } catch (error, stackTrace) {
      debugPrint('No se pudo guardar el mapa predeterminado: $error\n$stackTrace');
      emit(
        MapPreferenceFailed(
          style: previous,
          message: 'No se pudo guardar el mapa. Inténtalo de nuevo.',
        ),
      );
      emit(MapPreferenceLoaded(style: previous));
    } finally {
      _saving = false;
    }
  }
}
