// ENVÍO DE DATOS ANTROPOMÉTRICOS (archivo nuevo): al abrir la app, a las 12 am
// y al guardar los datos avanzados.
//
// La tarea de las 12 am es la misma de las actividades
// (activity_sync_scheduler.dart).

import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/data/source/local/preferences/anthro_notice_store.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/network/anthro_controller.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/anthropometric_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/send_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/take_shared_notice_usecase.dart';
import 'package:salud_ulv_app/src/features/services/check_connection.dart';

ISendAnthroUseCase createSendAnthroUseCase() => SendAnthroUsecase(
  AnthroLocalStorage(),
  AnthroExternalRepo(),
  CurrentUserSession(),
  CheckConnection(),
  const AnthroSharedNoticeStore(),
);

ITakeAnthroSharedNoticeUseCase createTakeAnthroSharedNoticeUseCase() =>
    TakeAnthroSharedNoticeUsecase(
      const AnthroSharedNoticeStore(),
      CurrentUserSession(),
    );

/// Ejecuta una tarea sin que corra dos veces a la vez. Si se pide mientras ya
/// corre, se repite al terminar: así entra lo guardado a mitad de un envío.
class CoalescingTask {
  CoalescingTask(this._task);

  final Future<bool> Function() _task;
  Future<bool>? _running;
  bool _again = false;

  /// Nunca lanza; false si la tarea falló o dejó algo pendiente.
  Future<bool> run() {
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    return _running = _loop();
  }

  Future<bool> _loop() async {
    var done = true;
    do {
      _again = false;
      try {
        done = await Future(_task);
      } catch (error) {
        debugPrint('El envío de antropométricos falló: $error');
        done = false;
      }
    } while (_again);
    _running = null;
    return done;
  }
}

/// Cambia cada vez que termina un envío, para que la pantalla revise el aviso.
final ValueNotifier<int> anthroSyncFinished = ValueNotifier<int>(0);

final _anthroSync = CoalescingTask(() => createSendAnthroUseCase().execute());

/// Envía lo pendiente. Nunca lanza.
Future<bool> syncAnthroNow() async {
  final done = await _anthroSync.run();
  anthroSyncFinished.value++;
  return done;
}
