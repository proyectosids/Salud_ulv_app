// MAPA PREDETERMINADO · eventos del ajuste Perfil > Mapa (archivo nuevo).

import 'package:salud_ulv_app/src/core/models/map_style.dart';

abstract class MapPreferenceEvent {
  const MapPreferenceEvent();
}

/// Lee el estilo guardado (al abrir la app).
class LoadMapPreferenceEvent extends MapPreferenceEvent {
  const LoadMapPreferenceEvent();
}

/// La persona eligió el mapa que quiere ver siempre.
class ChangeMapPreferenceEvent extends MapPreferenceEvent {
  const ChangeMapPreferenceEvent(this.style);

  final MapStyle style;
}
