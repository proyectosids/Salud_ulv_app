// Aviso pendiente de datos antropométricos compartidos (archivo nuevo).
//
// Se guarda en SharedPreferences. Lo escribe tanto la app como la tarea de las
// 12 am, que corre en otro isolate: por eso la lectura hace reload(), porque
// SharedPreferences guarda una copia en memoria por isolate.

import 'package:salud_ulv_app/src/core/repositories/repos/anthro_notice_repo.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AnthroSharedNoticeStore implements IAnthroSharedNoticeRepo {
  const AnthroSharedNoticeStore();

  static String _key(String userUUID) => 'anthro_shared_notice_$userUUID';

  @override
  Future<void> markPending(String userUUID) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_key(userUUID), true);
  }

  @override
  Future<bool> take(String userUUID) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.reload();
    final pending = preferences.getBool(_key(userUUID)) ?? false;
    if (pending) await preferences.remove(_key(userUUID));
    return pending;
  }
}
