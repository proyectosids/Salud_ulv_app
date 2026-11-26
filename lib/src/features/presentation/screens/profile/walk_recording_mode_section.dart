// UC-202 · Fase 2: sección "Ejercicios" del Perfil (archivo nuevo)
//
// Aquí la persona elige cómo se registran sus caminatas:
//  • Manual: ella inicia y termina la actividad (como siempre);
//  • Automático: la app la inicia sola al detectar que camina, aun con la app
//    cerrada, y la pausa / detiene / retoma según el movimiento.
//
// Sigue el patrón del selector de "Apariencia" (menú emergente sobre un
// ListTile) y los widgets del proyecto (CustomDialog, CustomSnackBar).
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
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/popups.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';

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

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showTitle) ...[
              CustomTextWidget(
                label: 'Ejercicios',
                fontSize: context.fontsSize.title,
                textAlign: TextAlign.left,
              ),
              SizedBox(height: context.spacing.sm),
            ],
            PopupMenuButton<WalkRecordingMode>(
              tooltip: 'Cambiar el registro de caminatas',
              enabled: !busy,
              initialValue: mode,
              onSelected: (selected) => _onSelected(context, selected),
              itemBuilder: (context) => [
                for (final option in WalkRecordingMode.values)
                  PopupMenuItem(
                    value: option,
                    child: Row(
                      children: [
                        Icon(option.icon, size: 20),
                        const SizedBox(width: 12),
                        Text(option.label),
                      ],
                    ),
                  ),
              ],
              child: Semantics(
                button: true,
                label: 'Registro de caminatas: ${mode.label}',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(mode.icon, color: context.colors.secondary),
                  title: const Text('Registro de caminatas'),
                  subtitle: Text('${mode.label} · ${mode.description}'),
                  trailing: busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.expand_more_rounded),
                ),
              ),
            ),
          ],
        );
      },
    );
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
      child: CustomTextWidget(label: _automaticExplanation),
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
      child: CustomTextWidget(label: state.message),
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
