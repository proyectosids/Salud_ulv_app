// UC-402 · ENVÍO DE ACTIVIDADES: al abrir la app y cada día a las 12 am.
// La tarea de las 12 am envía también los datos antropométricos pendientes
// (anthro_sync_service.dart).
//
// La tarea de las 12 am usa workmanager (WorkManager en Android, BGTaskScheduler
// en iOS). El sistema puede moverla, sobre todo en iOS; el envío al abrir la app
// es el respaldo.

import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:salud_ulv_app/src/core/config/app_config.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/cycling_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/pending_deletion_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/running_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/walk_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/network/exercise_controller.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/services/sync_schedule.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/sync_activities.dart';
import 'package:salud_ulv_app/src/features/services/anthro_sync_service.dart';
import 'package:workmanager/workmanager.dart';

/// El identificador no cambia: está declarado en Info.plist y AppDelegate.swift
/// y reemplaza la tarea semanal que ya tuvieran los teléfonos.
const activitySyncTaskId = 'com.azaiulv.saludUlvApp.weeklySummarySync';
const _activitySyncTaskName = 'activitySync';

ISyncActivitiesUseCase createSyncActivitiesUseCase() => SyncActivitiesUseCase(
  [WalkRepo(), RunningRepo(), CyclingRepo()],
  PendingDeletionRepo(),
  ExerciseController(),
  CurrentUserSession(),
);

Future<bool>? _running;

/// Envío al abrir la app. Nunca lanza ni corre dos veces a la vez.
Future<bool> syncActivitiesNow() => _running ??= createSyncActivitiesUseCase()
    .execute()
    .catchError((Object error) {
      debugPrint('El envío de actividades falló: $error');
      return false;
    })
    .whenComplete(() => _running = null);

/// Punto de entrada que ejecuta el sistema operativo (corre sin interfaz).
@pragma('vm:entry-point')
void activitySyncCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      DartPluginRegistrant.ensureInitialized();
      if (kReleaseMode) {
        debugPrint = (String? message, {int? wrapWidth}) {};
      }
      if (!dotenv.isInitialized) {
        await dotenv.load(fileName: '.env');
      }
      WidgetsFlutterBinding.ensureInitialized();
      // Actividades y antropométricos: ninguno de los dos lanza, así que un
      // fallo en uno no impide el otro. false = el sistema reintenta.
      final activitiesDone = await syncActivitiesNow();
      final anthroDone = await syncAnthroNow();
      return activitiesDone && anthroDone;
    } catch (error) {
      debugPrint('El envío programado falló: $error');
      return false;
    }
  });
}

class ActivitySyncScheduler {
  const ActivitySyncScheduler();

  static bool get _isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> ensureScheduled() async {
    if (!_isSupportedPlatform) return;
    try {
      final workmanager = Workmanager();
      await workmanager.initialize(activitySyncCallbackDispatcher);
      final testMode = AppConfig.syncTestMode;
      await workmanager.registerPeriodicTask(
        activitySyncTaskId,
        _activitySyncTaskName,
        // En modo de prueba, el mínimo de Android (15 minutos).
        frequency: testMode ? const Duration(minutes: 15) : const Duration(days: 1),
        initialDelay: testMode ? Duration.zero : delayUntilNextMidnight(DateTime.now()),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
        backoffPolicy: BackoffPolicy.exponential,
        backoffPolicyDelay: const Duration(minutes: 30),
      );
    } catch (error) {
      // Programar nunca debe impedir que la app arranque.
      debugPrint('No se pudo programar el envío de actividades: $error');
    }
  }
}
