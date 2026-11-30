// UC-202 · CONTROL DE ENERGÍA DEL SERVICIO EN ANDROID (archivo nuevo)
//
// El plugin del servicio en segundo plano mantiene el procesador despierto
// (wake lock) desde que arranca y nunca lo suelta. Para una actividad está bien,
// pero con el modo automático el servicio vive todo el día esperando movimiento:
// con ese seguro puesto el teléfono no podría dormir y la batería se iría.
//
// Este control, que habla con el plugin local native_step_channel:
//  • mantiene el procesador despierto solo mientras dura una actividad;
//  • lo suelta cuando el servicio queda en reposo.
//
// CAMBIO (notificaciones con color): el plugin del servicio no permite dar color
// a su notificación, así que [showSessionNotification] vuelve a dibujar la misma
// (mismo identificador) con el color de la paleta.
//
// Es "mejor esfuerzo": si el lado nativo no responde (o no es Android) no hace
// nada y el servicio se comporta como antes.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ServicePowerGuard {
  const ServicePowerGuard();

  // Debe coincidir con NativeStepChannelPlugin.POWER_CHANNEL_NAME (Kotlin).
  static const _channel = MethodChannel('com.azaiulv.salud_ulv_app/power');

  /// Empezó una actividad: el procesador no debe dormir mientras se registra.
  Future<void> holdForSession() => _invoke('holdSessionLock');

  /// Ya no hay actividad: se permite dormir al procesador.
  Future<void> releaseWhenIdle() => _invoke('releaseLocks');

  /// Modo automático en reposo: baja la notificación fija del servicio a
  /// prioridad mínima (queda oculta en la sección silenciosa).
  Future<void> showQuietNotification({
    required String title,
    required String content,
    int? color,
  }) => _invoke('showQuietNotification', {
    'title': title,
    'content': content,
    'color': color,
  });

  /// Pone color a la notificación fija del servicio. Si falla, queda la del
  /// plugin, sin color.
  Future<void> showSessionNotification({
    required String title,
    required String content,
    required int color,
  }) => _invoke('showSessionNotification', {
    'title': title,
    'content': content,
    'color': color,
  });

  Future<void> _invoke(String method, [Map<String, Object?>? arguments]) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } catch (error) {
      debugPrint('Service power control ($method) failed: $error');
    }
  }
}
