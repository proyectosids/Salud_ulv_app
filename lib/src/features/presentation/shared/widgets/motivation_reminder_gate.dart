// RECORDATORIO DE EJERCICIO · mantiene al día lo programado (archivo nuevo).
//
// Envuelve a MainWrapper. Vuelve a programar al conocer el rol, al regresar a
// la app (quedan siempre los próximos 30 días) y al cambiar la paleta (el color
// va dentro de cada notificación). Si la cuenta no es de Miembro, no queda
// nada programado.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/color_palettes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';

class MotivationReminderGate extends StatefulWidget {
  const MotivationReminderGate({
    super.key,
    required this.isMember,
    required this.sync,
    required this.child,
  });

  /// null mientras no se conozca el rol.
  final bool? isMember;

  final Future<void> Function({required bool isMember}) sync;

  final Widget child;

  @override
  State<MotivationReminderGate> createState() => _MotivationReminderGateState();
}

class _MotivationReminderGateState extends State<MotivationReminderGate> {
  late final AppLifecycleListener _lifecycle;
  AppPalette? _palette;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _sync);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Sin ámbito de tema (pruebas) no hay paleta que vigilar.
    final palette = context
        .dependOnInheritedWidgetOfExactType<ThemeControllerScope>()
        ?.notifier
        ?.palette;
    final changed = _palette != null && palette != _palette;
    _palette = palette;
    if (changed) _sync();
  }

  @override
  void didUpdateWidget(MotivationReminderGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isMember != widget.isMember) _sync();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _sync() {
    final isMember = widget.isMember;
    if (isMember != null) unawaited(widget.sync(isMember: isMember));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
