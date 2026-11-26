// Envío de datos antropométricos y su aviso (archivo nuevo).
//
// Envuelve la pantalla principal:
//  • al aparecer (abrir la app o iniciar sesión) pide el envío pendiente;
//  • muestra "Datos antropométricos compartidos con Salud ULV" si algo se envió,
//    ya sea ahora o con la app cerrada (12 am).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/anthropometric_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';

const anthroSharedMessage = 'Datos antropométricos compartidos con Salud ULV';

class AnthroSyncNotice extends StatelessWidget {
  const AnthroSyncNotice({
    super.key,
    required this.takeNoticeUsecase,
    required this.sync,
    required this.syncFinished,
    required this.child,
  });

  final ITakeAnthroSharedNoticeUseCase takeNoticeUsecase;

  /// Envía lo pendiente.
  final Future<void> Function() sync;

  /// Avisa cada vez que termina un envío en la app.
  final Listenable syncFinished;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          AnthroSharedNoticeBloc(takeNoticeUsecase: takeNoticeUsecase),
      child: BlocListener<AnthroSharedNoticeBloc, AnthroState>(
        listener: (context, state) {
          if (state is AnthroSent) {
            // En cola: al guardar datos avanzados no debe tapar "Registro
            // guardado".
            CustomSnackBar.showSuccess(
              context,
              anthroSharedMessage,
              replaceCurrent: false,
            );
          }
        },
        child: _SyncOnOpen(
          sync: sync,
          syncFinished: syncFinished,
          child: child,
        ),
      ),
    );
  }
}

class _SyncOnOpen extends StatefulWidget {
  const _SyncOnOpen({
    required this.sync,
    required this.syncFinished,
    required this.child,
  });

  final Future<void> Function() sync;
  final Listenable syncFinished;
  final Widget child;

  @override
  State<_SyncOnOpen> createState() => _SyncOnOpenState();
}

class _SyncOnOpenState extends State<_SyncOnOpen> {
  @override
  void initState() {
    super.initState();
    widget.syncFinished.addListener(_checkNotice);
    // Después del primer cuadro: la pantalla ya puede mostrar el aviso.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _checkNotice();
      unawaited(widget.sync());
    });
  }

  @override
  void dispose() {
    widget.syncFinished.removeListener(_checkNotice);
    super.dispose();
  }

  void _checkNotice() {
    if (!mounted) return;
    context.read<AnthroSharedNoticeBloc>().add(AnthroSharedNoticeRequested());
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
