// AVISO DE ACTUALIZACIÓN (archivo nuevo).
//
// Envuelve la pantalla principal: al aparecer pregunta a la tienda y, si hay una
// versión nueva, ofrece abrirla. Se puede dejar para después. En Android el
// aviso es la pantalla de Google Play.

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/app_update_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/app_update_bloc/app_update_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/app_update_bloc/app_update_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/app_update_bloc/app_update_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/launch_url.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/popups.dart';

class AppUpdateGate extends StatelessWidget {
  const AppUpdateGate({
    super.key,
    required this.useCase,
    required this.child,
    this.openStore = launchUrls,
  });

  /// null: en esta plataforma no se revisa.
  final ICheckAppUpdateUseCase? useCase;
  final Widget child;
  final Future<void> Function(String url) openStore;

  @override
  Widget build(BuildContext context) {
    final check = useCase;
    if (check == null) return child;

    return BlocProvider(
      lazy: false,
      create: (_) => AppUpdateBloc(useCase: check)..add(CheckAppUpdateEvent()),
      child: BlocListener<AppUpdateBloc, AppUpdateState>(
        listener: (context, state) {
          if (state is! AppUpdateAvailable) return;
          CustomDialog.show<void>(
            context,
            title: 'Actualización disponible',
            icon: Icons.system_update_rounded,
            showActions: true,
            okLabel: 'Actualizar',
            cancelLabel: 'Después',
            onOkPressed: () => openStore(state.update.storeUrl),
            child: Text(
              'Hay una versión nueva de Salud ULV (${state.update.version}).',
              textAlign: TextAlign.center,
            ),
          );
        },
        child: child,
      ),
    );
  }
}
