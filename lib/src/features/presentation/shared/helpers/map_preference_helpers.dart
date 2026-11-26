// MAPA PREDETERMINADO · ayudas para las pantallas con mapa (archivo nuevo).
//
// La pantalla de actividades y la de ruta recorrida necesitan del bloc de
// Perfil > Mapa: con qué estilo abrir y (la de actividades) enterarse si la
// persona lo cambia. Estas ayudas se lo piden sin fallar cuando el bloc no está
// en el árbol (pruebas de pantalla): entonces el mapa es el normal y no hay
// nada que escuchar.

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/map_style.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_state.dart';

MapPreferenceBloc? _maybePreferenceBloc(BuildContext context) {
  try {
    return context.read<MapPreferenceBloc>();
  } catch (_) {
    // No hay bloc de preferencia en este árbol (provider avisa con una
    // excepción de "proveedor no encontrado"): se trabaja sin él.
    return null;
  }
}

/// El estilo de mapa que la persona eligió en Perfil > Mapa; el mapa normal si
/// todavía no se leyó, nunca se eligió o no hay bloc.
MapStyle preferredMapStyle(BuildContext context) =>
    _maybePreferenceBloc(context)?.state.style ?? MapStyle.normal;

/// Un escucha que avisa con [onChanged] cada vez que la persona cambia su mapa
/// predeterminado (y cuando termina de leerse al abrir la app). Es null si no
/// hay bloc, para usarlo con `?` dentro de la lista `providers` de un
/// MultiBlocProvider.
BlocListener<MapPreferenceBloc, MapPreferenceState>? mapPreferenceBlocListener(
  BuildContext context, {
  required ValueChanged<MapStyle> onChanged,
}) {
  final bloc = _maybePreferenceBloc(context);
  if (bloc == null) return null;

  return BlocListener<MapPreferenceBloc, MapPreferenceState>(
    bloc: bloc,
    listenWhen: (previous, current) => previous.style != current.style,
    listener: (context, state) => onChanged(state.style),
  );
}
