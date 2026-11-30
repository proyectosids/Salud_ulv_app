// AVISO DE ACTUALIZACIÓN (archivo nuevo): arma la revisión según la tienda:
// App Store en iPhone/iPad y Google Play en Android.

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:salud_ulv_app/src/core/data/source/network/app_store_controller.dart';
import 'package:salud_ulv_app/src/core/data/source/network/play_store_controller.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/app_update_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/app_update/check_app_update_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/app_update/play_update_usecase.dart';

/// null en las plataformas sin tienda (web y escritorio).
ICheckAppUpdateUseCase? createCheckAppUpdateUseCase() {
  if (kIsWeb) return null;
  if (defaultTargetPlatform == TargetPlatform.android) {
    return PlayUpdateUseCase(PlayStoreController());
  }
  if (defaultTargetPlatform != TargetPlatform.iOS) return null;
  return CheckAppUpdateUseCase(AppStoreController(), () async {
    final info = await PackageInfo.fromPlatform();
    return (bundleId: info.packageName, version: info.version);
  });
}
