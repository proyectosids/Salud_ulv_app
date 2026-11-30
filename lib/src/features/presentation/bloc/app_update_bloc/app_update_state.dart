// AVISO DE ACTUALIZACIÓN · estados (archivo nuevo).

import 'package:salud_ulv_app/src/core/models/app_update.dart';

abstract class AppUpdateState {}

class AppUpdateUnknown extends AppUpdateState {}

class AppUpdateAvailable extends AppUpdateState {
  AppUpdateAvailable(this.update);

  final AppUpdate update;
}
