import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/app_update_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/app_update/play_update_usecase.dart';

// Aviso de actualización en Android (Google Play simulado).

class _Play implements IPlayStoreRepo {
  _Play({this.available = false, this.error});

  final bool available;
  final Object? error;
  int started = 0;

  @override
  Future<bool> hasUpdate() async {
    if (error != null) throw error!;
    return available;
  }

  @override
  Future<void> startUpdate() async => started++;
}

void main() {
  test('abre la pantalla de Google Play solo si hay versión nueva', () async {
    final withUpdate = _Play(available: true);
    final upToDate = _Play();

    expect(await PlayUpdateUseCase(withUpdate).execute(), isNull);
    expect(await PlayUpdateUseCase(upToDate).execute(), isNull);

    expect(withUpdate.started, 1);
    expect(upToDate.started, 0);
  });

  test('si Google Play falla no pasa nada', () async {
    final play = _Play(error: Exception('app no instalada desde Play'));

    expect(await PlayUpdateUseCase(play).execute(), isNull);
    expect(play.started, 0);
  });
}
