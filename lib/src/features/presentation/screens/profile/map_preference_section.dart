// PERFIL > MAPA (archivo nuevo)
//
// Aquí la persona elige el mapa que quiere ver siempre: es con el que se abre
// la pantalla de actividades y la de ruta recorrida. Dentro de esas pantallas
// puede cambiarlo solo por esa vez con el botón de estilos del mapa, sin tocar
// lo guardado.
//
// Muestra exactamente el mismo listado que el botón de estilos del mapa
// (mapStyleMenuEntries: planos, una línea y los 3D). Sigue el patrón del
// selector de "Apariencia" (menú emergente sobre un ListTile) y los widgets del
// proyecto (CustomSnackBar). El estilo se guarda con shared_preferences (ver
// MapPreferenceBloc).

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/map_style.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart'
    show mapStyleIcon, mapStyleMenuEntries, mapStyleName;
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';

class MapPreferenceSection extends StatelessWidget {
  const MapPreferenceSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomTextWidget(
          label: 'Mapa',
          fontSize: context.fontsSize.title,
          textAlign: TextAlign.left,
        ),
        SizedBox(height: context.spacing.sm),
        const _MapStyleSelector(),
      ],
    );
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

        return PopupMenuButton<MapStyle>(
          tooltip: 'Elegir el mapa predeterminado',
          initialValue: style,
          onSelected: (selected) => context.read<MapPreferenceBloc>().add(
            ChangeMapPreferenceEvent(selected),
          ),
          itemBuilder: (context) => mapStyleMenuEntries(context, style),
          child: Semantics(
            button: true,
            label: 'Mapa predeterminado: $styleName',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(mapStyleIcon(style), color: context.colors.secondary),
              title: const Text('Mapa predeterminado'),
              subtitle: Text(
                '$styleName · Se abre en Actividades y al ver una ruta',
              ),
              trailing: const Icon(Icons.expand_more_rounded),
            ),
          ),
        );
      },
    );
  }
}
