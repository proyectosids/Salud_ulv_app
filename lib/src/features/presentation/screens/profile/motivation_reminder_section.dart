// RECORDATORIO DE EJERCICIO · sección "Recordatorios" del Perfil (archivo
// nuevo).
//
// Un interruptor para recibir el mensaje diario y, encendido, la hora (6:00 por
// defecto). Si el teléfono bloquea las notificaciones se explica y se ofrece
// abrir los ajustes.
//
// CAMBIO (listado uniforme): las filas van en un SettingsGroup.

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/motivation_reminder_bloc/motivation_reminder_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/motivation_reminder_bloc/motivation_reminder_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/motivation_reminder_bloc/motivation_reminder_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/popups.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/settings_tiles.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/soft_accents.dart';

/// "6:00 a. m.", "12:30 p. m."
String formatReminderTime(int hour, int minute) {
  final period = hour < 12 ? 'a. m.' : 'p. m.';
  final hour12 = hour % 12 == 0 ? 12 : hour % 12;
  return '$hour12:${minute.toString().padLeft(2, '0')} $period';
}

class MotivationReminderSection extends StatefulWidget {
  const MotivationReminderSection({super.key});

  @override
  State<MotivationReminderSection> createState() =>
      _MotivationReminderSectionState();
}

class _MotivationReminderSectionState extends State<MotivationReminderSection> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Al volver de los ajustes del teléfono se revisa otra vez el permiso.
    _lifecycle = AppLifecycleListener(
      onResume: () => context.read<MotivationReminderBloc>().add(
        const LoadMotivationReminderEvent(),
      ),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MotivationReminderBloc, MotivationReminderState>(
      listener: (context, state) {
        switch (state) {
          case MotivationReminderChanged():
            CustomSnackBar.showSuccess(
              context,
              state.reminder.enabled
                  ? 'Recordatorio a las '
                        '${formatReminderTime(state.reminder.hour, state.reminder.minute)}'
                  : 'Recordatorio apagado',
            );
          case MotivationReminderPermissionDenied():
            _showPermissionDialog(context);
          case MotivationReminderFailed():
            CustomSnackBar.showError(
              context,
              'No se pudo cambiar el recordatorio',
            );
          default:
            break;
        }
      },
      builder: (context, state) {
        final reminder = state.reminder;
        final time = formatReminderTime(reminder.hour, reminder.minute);
        final blocked = reminder.enabled && !state.permissionGranted;
        final bloc = context.read<MotivationReminderBloc>();

        return SettingsGroup(
          title: 'Recordatorios',
          children: [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.symmetric(
                horizontal: context.spacing.md,
              ),
              secondary: const SoftIcon(Icons.notifications_active_rounded),
              activeTrackColor: context.colors.secondary,
              // El tema usa el mismo color como "onPrimary", que es el de la
              // perilla por omisión: sin esto queda invisible sobre el riel.
              activeThumbColor: context.colors.readableOn(
                context.colors.secondary,
                preferred: context.colors.surface,
              ),
              title: Text(
                'Recordatorio diario',
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: context.fontsSize.body,
                ),
              ),
              subtitle: Text(
                blocked
                    ? 'Las notificaciones están desactivadas en el teléfono.'
                    : 'Un mensaje para animarte a moverte.',
              ),
              value: reminder.enabled,
              onChanged: state.busy
                  ? null
                  : (value) => bloc.add(ToggleMotivationReminderEvent(value)),
            ),
            if (reminder.enabled)
              SettingsTile(
                icon: Icons.schedule_rounded,
                title: 'Hora',
                subtitle: time,
                enabled: !state.busy,
                onTap: () => _pickTime(context, reminder.hour, reminder.minute),
              ),
            if (blocked)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () =>
                      bloc.add(const OpenMotivationReminderSettingsEvent()),
                  style: TextButton.styleFrom(
                    foregroundColor: context.colors.softTitle,
                  ),
                  child: const Text('Abrir ajustes'),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _pickTime(BuildContext context, int hour, int minute) async {
    final bloc = context.read<MotivationReminderBloc>();
    final colors = context.colors;

    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: hour, minute: minute),
      helpText: 'Hora del recordatorio',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
      hourLabelText: 'Hora',
      minuteLabelText: 'Minutos',
      builder: (pickerContext, child) {
        final theme = Theme.of(pickerContext);
        // Mismo criterio que el calendario de la fecha de nacimiento.
        final onAccent = colors.readableOn(
          colors.secondary,
          preferred: theme.brightness == Brightness.dark
              ? colors.textPrimary
              : colors.textAlt,
        );
        final buttons = TextButton.styleFrom(foregroundColor: colors.softTitle);

        return Localizations.override(
          context: pickerContext,
          locale: const Locale('es', 'MX'),
          delegates: GlobalMaterialLocalizations.delegates,
          child: Theme(
            data: theme.copyWith(
              textTheme: theme.textTheme.apply(
                bodyColor: colors.textPrimary,
                displayColor: colors.textPrimary,
              ),
              colorScheme: theme.colorScheme.copyWith(
                primary: colors.secondary,
                onPrimary: onAccent,
                primaryContainer: colors.softFill,
                onPrimaryContainer: colors.textPrimary,
                tertiaryContainer: colors.softFillAlt,
                onTertiaryContainer: colors.textPrimary,
                surface: colors.surface,
                onSurface: colors.textPrimary,
                onSurfaceVariant: colors.textPrimary,
              ),
              timePickerTheme: TimePickerThemeData(
                backgroundColor: colors.surface,
                cancelButtonStyle: buttons,
                confirmButtonStyle: buttons,
              ),
            ),
            child: child!,
          ),
        );
      },
    );

    if (picked == null) return;
    if (picked.hour == hour && picked.minute == minute) return;
    bloc.add(ChangeMotivationReminderTimeEvent(picked.hour, picked.minute));
  }

  void _showPermissionDialog(BuildContext context) {
    final bloc = context.read<MotivationReminderBloc>();

    CustomDialog.show(
      context,
      title: 'Falta un permiso',
      icon: Icons.lock_outline_rounded,
      showActions: true,
      okLabel: 'Abrir ajustes',
      cancelLabel: 'Ahora no',
      onOkPressed: () => bloc.add(const OpenMotivationReminderSettingsEvent()),
      child: const CustomTextWidget(
        maxLines: null,
        label:
            'Para enviarte el recordatorio, activa las notificaciones de '
            'Salud ULV en los ajustes del teléfono y vuelve a encenderlo.',
      ),
    );
  }
}
