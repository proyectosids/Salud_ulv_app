// AVISO DE ACTUALIZACIÓN (archivo nuevo): compara la versión instalada con la
// publicada. Un fallo (sin internet, tienda caída) nunca estorba: no hay aviso.

import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/models/app_update.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/app_update_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/app_update_usecase.dart';

typedef InstalledApp = ({String bundleId, String version});

class CheckAppUpdateUseCase implements ICheckAppUpdateUseCase {
  const CheckAppUpdateUseCase(this.store, this.installedApp);

  final IAppStoreRepo store;
  final Future<InstalledApp> Function() installedApp;

  @override
  Future<AppUpdate?> execute() async {
    try {
      final installed = await installedApp();
      final published = await store.getPublished(installed.bundleId);
      if (published == null) return null;
      return isNewerVersion(published.version, installed.version)
          ? published
          : null;
    } catch (error) {
      debugPrint('No se pudo revisar si hay actualización: $error');
      return null;
    }
  }
}

/// Compara número por número: 1.10.0 es mayor que 1.9.0 y 1.3 igual que 1.3.0.
bool isNewerVersion(String published, String installed) {
  List<int> parts(String version) =>
      version.split('.').map((part) => int.parse(part.trim())).toList();

  final a = parts(published);
  final b = parts(installed);
  for (var i = 0; i < a.length || i < b.length; i++) {
    final left = i < a.length ? a[i] : 0;
    final right = i < b.length ? b[i] : 0;
    if (left != right) return left > right;
  }
  return false;
}
