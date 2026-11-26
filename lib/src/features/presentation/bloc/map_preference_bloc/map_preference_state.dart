// MAPA PREDETERMINADO · estados del ajuste Perfil > Mapa (archivo nuevo).
//
// Todos llevan el estilo vigente. Los estados de aviso (cambió, falló) son
// transitorios: el bloc los emite y enseguida vuelve a [MapPreferenceLoaded],
// igual que WalkRecordingModeBloc.

import 'package:salud_ulv_app/src/core/models/map_style.dart';

abstract class MapPreferenceState {
  const MapPreferenceState({required this.style});

  final MapStyle style;
}

/// Todavía no se leyó el estilo guardado: mientras tanto, el mapa normal.
class MapPreferenceInitial extends MapPreferenceState {
  const MapPreferenceInitial() : super(style: MapStyle.normal);
}

class MapPreferenceLoaded extends MapPreferenceState {
  const MapPreferenceLoaded({required super.style});
}

/// El estilo cambió y quedó guardado (aviso para confirmarlo en pantalla).
class MapPreferenceChanged extends MapPreferenceState {
  const MapPreferenceChanged({required super.style});
}

/// No se pudo guardar: el estilo sigue siendo el anterior.
class MapPreferenceFailed extends MapPreferenceState {
  const MapPreferenceFailed({required super.style, required this.message});

  final String message;
}
