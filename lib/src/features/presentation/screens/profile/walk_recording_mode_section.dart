// UC-202 · Fase 2: sección "Ejercicios" del Perfil (archivo nuevo)
//
// Aquí la persona elige cómo se registran sus caminatas:
//  • Manual: ella inicia y termina la actividad (como siempre);
//  • Automático: la app la inicia sola al detectar que camina, aun con la app
//    cerrada, y la pausa / detiene / retoma según el movimiento.
//
// CAMBIO (listado uniforme): la fila es un SettingsTile y el modo se elige en
// un diálogo (antes un menú emergente).
//
// Al elegir "Automático" primero se explica qué hará la app y qué permisos
// necesita; solo si la persona acepta se piden. Si algún permiso falta, el modo
// no cambia y se ofrece abrir los ajustes del sistema.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/popups.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/settings_tiles.dart';

extension WalkRecordingModeLabels on WalkRecordingMode {
  String get label => switch (this) {
    WalkRecordingMode.manual => 'Manual',
    WalkRecordingMode.automatic => 'Automático',
  };

  String get description => switch (this) {
    WalkRecordingMode.manual => 'Tú inicias y terminas la actividad.',
    WalkRecordingMode.automatic =>
      'Se inicia sola al detectar que caminas, incluso con la app cerrada.',
  };

  IconData get icon => switch (this) {
    WalkRecordingMode.manual => Icons.touch_app_rounded,
    WalkRecordingMode.automatic => Icons.auto_mode_rounded,
  };
}

class WalkRecordingModeSection extends StatelessWidget {
  // UC-208: [showTitle] false cuando la sección va dentro de "Ejercicios"
  // (ExerciseSettingsSection), que pone el título una sola vez para juntar
  // todos los ajustes de ejercicio. Por defecto conserva el título de antes.
  const WalkRecordingModeSection({super.key, this.showTitle = true});

  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<WalkRecordingModeBloc, WalkRecordingModeState>(
      listener: (context, state) {
        switch (state) {
          case WalkRecordingModeChanged():
            CustomSnackBar.showSuccess(
              context,
              state.mode.isAutomatic
                  ? 'Registro automático activado'
                  : 'Registro manual activado',
            );
          case WalkRecordingModeFailed():
            CustomSnackBar.showError(context, state.message);
          case WalkRecordingModePermissionsMissing():
            _showPermissionsDialog(context, state);
          default:
            break;
        }
      },
      builder: (context, state) {
        final busy = state is WalkRecordingModeChanging;
        final mode = state.mode;

        final tile = SettingsTile(
          icon: mode.icon,
          title: 'Registro de caminatas',
          subtitle: mode.label,
          busy: busy,
          onTap: () => _chooseMode(context, mode),
        );

        return showTitle
            ? SettingsGroup(title: 'Ejercicios', children: [tile])
            : tile;
      },
    );
  }

  Future<void> _chooseMode(
    BuildContext context,
    WalkRecordingMode current,
  ) async {
    final selected = await showOptionsDialog<WalkRecordingMode>(
      context,
      title: 'Registro de caminatas',
      selected: current,
      options: [
        for (final option in WalkRecordingMode.values)
          SettingsOption(
            value: option,
            label: option.label,
            description: option.description,
            icon: option.icon,
          ),
      ],
    );
    if (selected == null || !context.mounted) return;
    _onSelected(context, selected);
  }

  void _onSelected(BuildContext context, WalkRecordingMode selected) {
    final bloc = context.read<WalkRecordingModeBloc>();
    if (selected == bloc.state.mode) return;

    // Manual no pide nada. Automático se explica antes de pedir permisos.
    if (!selected.isAutomatic) {
      bloc.add(ChangeWalkRecordingModeEvent(selected));
      return;
    }

    CustomDialog.show(
      context,
      title: 'Registro automático',
      icon: Icons.auto_mode_rounded,
      showActions: true,
      okLabel: 'Activar',
      onOkPressed: () => bloc.add(ChangeWalkRecordingModeEvent(selected)),
      // Completa: con el límite de 4 líneas no se veían los permisos.
      child: CustomTextWidget(label: _automaticExplanation, maxLines: null),
    );
  }

  void _showPermissionsDialog(
    BuildContext context,
    WalkRecordingModePermissionsMissing state,
  ) {
    final bloc = context.read<WalkRecordingModeBloc>();

    CustomDialog.show(
      context,
      title: 'Falta un permiso',
      icon: Icons.lock_outline_rounded,
      showActions: state.canOpenSettings,
      showCloseButton: !state.canOpenSettings,
      okLabel: 'Abrir ajustes',
      cancelLabel: 'Ahora no',
      onOkPressed: () => bloc.add(OpenWalkRecordingSettingsEvent()),
      child: CustomTextWidget(label: state.message, maxLines: null),
    );
  }

  // Android obliga a mostrar una notificación fija a cualquier app que vigile
  // el movimiento en segundo plano; en iOS no existe, pero la ubicación en
  // segundo plano sí se nota.
  static String get _automaticExplanation {
    final system = defaultTargetPlatform == TargetPlatform.iOS
        ? 'Para mantener la app atenta usa la ubicación en segundo plano con '
              'bajo consumo.'
        : 'Mientras esté activo verás una notificación permanente de Salud '
              'ULV: Android la exige para seguir atento al movimiento.';

    return 'Salud ULV iniciará sola una caminata cuando detecte que estás '
        'caminando, incluso con la app cerrada, y la pausará o terminará '
        'cuando dejes de moverte. Se cierra y se guarda cada día a las 00:00.\n\n'
        'Para lograrlo necesita:\n'
        '• Actividad física, para contar tus pasos.\n'
        '• Ubicación «Siempre», para registrar tu recorrido con la app cerrada.\n'
        '• Notificaciones, para avisarte cuando algo cambie.\n\n'
        '$system\n\n'
        'Puedes volver al modo manual cuando quieras.';
  }
}
