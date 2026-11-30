// PERFIL > MAPA (archivo nuevo)
//
// Aquí la persona elige el mapa que quiere ver siempre: es con el que se abre
// la pantalla de actividades y la de ruta recorrida. Dentro de esas pantallas
// puede cambiarlo solo por esa vez con el botón de estilos del mapa, sin tocar
// lo guardado.
//
// Muestra los mismos estilos que el botón de estilos del mapa (planos, una
// línea y los 3D). El estilo se guarda con shared_preferences (ver
// MapPreferenceBloc).
//
// CAMBIO (listado uniforme): la fila es un SettingsTile y el estilo se elige en
// un diálogo (antes un menú emergente).

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/map_style.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart'
    show mapStyleIcon, mapStyleName;
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/settings_tiles.dart';

class MapPreferenceSection extends StatelessWidget {
  const MapPreferenceSection({super.key});

  @override
  Widget build(BuildContext context) {
    return const SettingsGroup(title: 'Mapa', children: [_MapStyleSelector()]);
  }
}

class _MapStyleSelector extends StatelessWidget {
  const _MapStyleSelector();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MapPreferenceBloc, MapPreferenceState>(
      listener: (context, state) {
        switch (state) {
          case MapPreferenceChanged():
            CustomSnackBar.showSuccess(
              context,
              'Mapa predeterminado: ${mapStyleName(state.style)}',
            );
          case MapPreferenceFailed():
            CustomSnackBar.showError(context, state.message);
          default:
            break;
        }
      },
      builder: (context, state) {
        final MapStyle style = state.style;
        final String styleName = mapStyleName(style);

        return SettingsTile(
          icon: mapStyleIcon(style),
          title: 'Mapa predeterminado',
          subtitle: '$styleName · Se abre en Actividades y rutas',
          onTap: () => _chooseStyle(context, style),
        );
      },
    );
  }

  Future<void> _chooseStyle(BuildContext context, MapStyle current) async {
    final bloc = context.read<MapPreferenceBloc>();
    const styles = MapStyle.values;

    final selected = await showOptionsDialog<MapStyle>(
      context,
      title: 'Mapa predeterminado',
      selected: current,
      options: [
        for (var i = 0; i < styles.length; i++)
          SettingsOption(
            value: styles[i],
            label: mapStyleName(styles[i]),
            icon: mapStyleIcon(styles[i]),
            // Una línea separa los mapas planos de los 3D.
            dividerBefore: styles[i].is3D && i > 0 && !styles[i - 1].is3D,
          ),
      ],
    );
    if (selected == null || selected == current) return;
    bloc.add(ChangeMapPreferenceEvent(selected));
  }
}
