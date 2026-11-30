import 'dart:async'; // UC-202 · Fase 2 (unawaited)
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/cycling_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/running_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/anthro_repo.dart'; // CAMBIO (peso)
import 'package:salud_ulv_app/src/core/usecase/auth/check_auth_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/auth/refresh_session_usecase.dart'; // sesión de 21 días
import 'package:salud_ulv_app/src/core/usecase/auth/close_guest_session_usecase.dart'; // INVITADO DESACTIVADO
import 'package:salud_ulv_app/src/core/data/source/network/auth_controller.dart'; // renovación de sesión
import 'package:salud_ulv_app/src/features/services/activity_sync_scheduler.dart'; // UC-402
import 'package:salud_ulv_app/src/features/services/anthro_sync_service.dart'; // envío de antropométricos
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/cycling_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/trackers/running_usecase.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sensors/accelerometer_sensor.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sensors/geolocator_sensor.dart';
// UC-202: la caminata se arma en walk_tracker_factory.dart / remote_walk_tracker.dart
// import 'package:salud_ulv_app/src/core/data/source/local/sqflite/walk_samples_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_event.dart';
import 'package:salud_ulv_app/src/features/services/remote_walk_tracker.dart';
import 'package:salud_ulv_app/src/features/services/walk_tracker_factory.dart';
// UC-202 · Fase 2: modo automático
import 'package:salud_ulv_app/src/core/data/source/local/preferences/exercise_preferences_store.dart';
import 'package:salud_ulv_app/src/features/services/exercise_activity_gate.dart';
// UC-208: metas de ejercicio
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/exercise_goal_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_exercise_goals.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/set_exercise_goal.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart';
// Fotos del perfil
import 'package:salud_ulv_app/src/core/data/source/local/files/profile_photo_store.dart';
import 'package:salud_ulv_app/src/core/usecase/profile/profile_photo_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_photo_bloc/profile_photo_bloc.dart';
import 'package:salud_ulv_app/src/features/services/profile_photo_picker.dart';
import 'package:salud_ulv_app/src/core/services/offline_map/offline_map_store.dart'; // Mapas sin conexión
import 'package:salud_ulv_app/src/features/presentation/bloc/offline_map_bloc/offline_map_cubit.dart'; // Mapas sin conexión
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_backend.dart' show map3DStyleUrl; // Mapas sin conexión
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_event.dart';
// Mapa predeterminado (Perfil > Mapa).
import 'package:salud_ulv_app/src/core/data/source/local/preferences/map_preferences_store.dart';
import 'package:salud_ulv_app/src/core/usecase/map/map_style_preference_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/map_preference_bloc/map_preference_event.dart';
import 'package:salud_ulv_app/src/features/services/background_service.dart';
// Recordatorio de ejercicio: toques en la notificación y sesión vencida.
import 'package:salud_ulv_app/src/features/services/local_notifications.dart';
import 'package:salud_ulv_app/src/features/services/motivation_reminder_factory.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/data/source/token/token.dart';
import 'package:salud_ulv_app/src/core/data/source/token/token_storage.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/user_repo.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/auth_bloc/auth_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/auth_bloc/auth_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/auth_bloc/auth_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/auth/splash_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/main_wrapper.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:salud_ulv_app/src/features/services/exercise_permission_service.dart';
import 'package:salud_ulv_app/src/features/services/loading_widgets_service.dart';
import 'package:salud_ulv_app/src/features/services/map_tile_cache_service.dart';
import 'package:salud_ulv_app/src/features/services/responsive_service.dart';

import 'src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/map_error_handling.dart';

void main() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  // Un fallo de red de los mapas nunca debe quedar como error sin atender.
  installMapErrorSafetyNet();
  await dotenv.load(fileName: '.env');
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  // INVITADO DESACTIVADO: cierra una sesión de invitado que siguiera abierta.
  // Va antes de initializeService(), que lee el modo de registro de caminatas.
  final closedGuestSession = await _closeGuestSession();
  await initializeService();
  // Recordatorio de ejercicio: registra qué hacer al tocarlo y revisa si la app
  // se abrió desde él (entonces MainWrapper abre Actividades).
  await prepareNotificationTaps();
  // UC-402: las actividades pendientes se envían al abrir la app (también al
  // volver a ella) y cada día a las 12 am. No espera ni impide el arranque.
  // Los antropométricos siguen los mismos momentos; al abrir los envía
  // MainWrapper (AnthroSyncNotice), que también cubre el inicio de sesión.
  unawaited(const ActivitySyncScheduler().ensureScheduled());
  unawaited(syncActivitiesNow());
  AppLifecycleListener(
    onResume: () {
      unawaited(syncActivitiesNow());
      unawaited(syncAnthroNow());
    },
  );
  try {
    await MapTileCacheService.initialize();
  } catch (error) {
    debugPrint('No se pudo inicializar la caché persistente del mapa: $error');
  }
  final exercisePermissionService = ExercisePermissionService();
  final themeController = ThemeController();
  await themeController.load();

  // UC-202 · Fase 2: la caminata se crea una sola vez porque la usan dos sitios:
  // el bloc de ejercicios (iniciar / pausar / guardar) y Perfil > Ejercicios
  // (activar el modo automático). La compuerta le dice al modo automático de iOS
  // si hay otra actividad en curso.
  final activityGate = ExerciseActivityGate();
  final walk = _createWalkTracker(activityGate);

  // INVITADO DESACTIVADO: si el servicio ya estaba en marcha (p. ej. arrancó al
  // encender el teléfono), se le apaga la detección, como al cerrar sesión.
  if (closedGuestSession) {
    unawaited(
      walk.autoRecorder
          .setAutomaticRecording(false)
          .catchError((Object _) => false),
    );
  }

  // En iOS el modo automático lo escucha la propia app: si la persona lo dejó
  // activado, se enciende al abrir. En Android lo hace el servicio al arrancar
  // (ver initializeService).
  if (defaultTargetPlatform != TargetPlatform.android) {
    unawaited(_restoreAutomaticRecording(walk.autoRecorder));
  }

  runApp(
    ThemeControllerScope(
      controller: themeController,
      child: MultiBlocProvider(
        providers: [
          RepositoryProvider<IAutoRecordable>.value(value: walk.autoRecorder),
          BlocProvider(
            create: (_) => CheckAuthBloc(
              checkAuthUseCase: CheckAuthUsecase(
                TokenStorage(),
                TokenHandler(),
                CurrentUserSession(),
                UserLocalRepo(),
                // Renovación de sesión: cada vez que se abre la app con un
                // token vigente se cambia por uno nuevo (21 días).
                refreshSession: RefreshSessionUseCase(
                  TokenStorage(),
                  TokenHandler(),
                  AuthHTTPController(),
                ),
              ),
            )..add(CheckAuthEvent()),
          ),

          // UC-208: metas de ejercicio. Un solo bloc para toda la app: Perfil
          // las modifica y la sesión activa y el progreso las leen. Cada
          // pantalla que las muestra pide recargarlas al abrirse, por si cambió
          // la cuenta.
          BlocProvider(
            create: (_) {
              final goalRepo = ExerciseGoalLocalRepo();
              final session = CurrentUserSession();
              return ExerciseGoalsBloc(
                getGoalsUseCase: GetExerciseGoalsUseCase(goalRepo, session),
                setGoalUseCase: SetExerciseGoalUseCase(goalRepo, session),
              )..add(const LoadExerciseGoalsEvent());
            },
          ),

          // Mapa predeterminado: un solo bloc para toda la app. Perfil > Mapa lo
          // cambia y la pantalla de actividades y la de ruta recorrida lo leen
          // para abrir con el mapa que la persona eligió (se guarda en el
          // dispositivo con shared_preferences).
          BlocProvider(
            create: (_) => MapPreferenceBloc(
              useCase: const MapStylePreferenceUseCase(MapPreferencesStore()),
            )..add(const LoadMapPreferenceEvent()),
          ),

          // Fotos del perfil: un solo bloc para toda la app. Perfil las cambia y
          // el encabezado de Inicio muestra la de perfil. Cada pantalla pide
          // recargarlas al abrirse, por si cambió la cuenta.
          BlocProvider(
            create: (_) => ProfilePhotoBloc(
              useCase: ProfilePhotoUseCase(
                const ProfilePhotoStore(),
                const ProfilePhotoPicker(),
                CurrentUserSession(),
              ),
            ),
          ),

          // Mapas sin conexión: guarda la zona alrededor de la persona (sola o
          // con el botón) para verla sin red. Un solo cubit para toda la app.
          BlocProvider(
            create: (_) => OfflineMapCubit(
              store: MaplibreOfflineMapStore(styleUrl: map3DStyleUrl),
              connectivity: ConnectivityPlusProbe(),
            )..start(),
          ),

          BlocProvider(
            create: (_) => ExerciseTrackingBloc(
              permissionService: exercisePermissionService,
              activityGate: activityGate, // UC-202 · Fase 2
              usecases: {
                ExerciseType.walk: walk.tracker, // UC-202
                ExerciseType.running: RunningActivityUsecase(
                  RunningRepo(),
                  RunningSamplesRepo(),
                  CurrentUserSession(),
                  AnthroLocalStorage(), // CAMBIO (peso para las calorías)
                  AccelerometerSensor(),
                  GeolocatorSensor(),
                ),
                ExerciseType.cycling: CyclingActivityUsecase(
                  CyclingRepo(),
                  CyclingSamplesRepo(),
                  CurrentUserSession(),
                  AnthroLocalStorage(), // CAMBIO (peso para las calorías)
                  GeolocatorSensor(),
                ),
              },
              // UC-202: al abrir la app, retoma una caminata que siga en el
              // servicio en segundo plano (Android).
            )..add(SyncExerciseEvent()),
          ),
        ],
        child: const MyApp(),
      ),
    ),
  );
}

// UC-202: dónde vive el motor de la caminata depende del sistema.
//  • Android: dentro del servicio en segundo plano, para que siga con la app
//    cerrada. Aquí solo hay un control remoto del servicio.
//  • iOS: no existe un servicio equivalente. El motor corre en la app y sigue en
//    segundo plano gracias al modo de ubicación (UIBackgroundModes en
//    Info.plist y la configuración de GeolocatorSensor).
//
// UC-202 · Fase 2: devuelve el mismo objeto con dos vistas (el rastreador del
// bloc y el control del modo automático de Perfil).
({IExerciseTrackUseCase tracker, IAutoRecordable autoRecorder})
_createWalkTracker(ExerciseActivityGate activityGate) {
  if (defaultTargetPlatform == TargetPlatform.android) {
    final remote = RemoteWalkTracker(
      transport: walkServiceUiTransport(),
      isServiceRunning: isBackgroundServiceRunning,
      startService: startBackgroundService, // para activar el modo automático
    );
    return (tracker: remote, autoRecorder: remote);
  }
  final local = createSupervisedWalkTracker(
    canStartAutomatically: () => !activityGate.isBusy,
  );
  return (tracker: local, autoRecorder: local);
}

// INVITADO DESACTIVADO: devuelve true si cerró una sesión de invitado. Nunca
// lanza: si algo falla, la app arranca igual.
Future<bool> _closeGuestSession() async {
  try {
    return await CloseGuestSessionUseCase(
      TokenStorage(),
      TokenHandler(),
      const ExercisePreferencesStore(),
    ).execute();
  } catch (error) {
    debugPrint('No se pudo cerrar la sesión de invitado: $error');
    return false;
  }
}

// UC-202 · Fase 2: enciende el modo automático (iOS) si quedó guardado. Nunca
// lanza: si algo falla, la app sigue en modo manual.
Future<void> _restoreAutomaticRecording(IAutoRecordable recorder) async {
  try {
    final mode = await const ExercisePreferencesStore().loadWalkRecordingMode();
    if (mode.isAutomatic) await recorder.setAutomaticRecording(true);
  } catch (error) {
    debugPrint('No se pudo restaurar el registro automático: $error');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = ThemeControllerScope.of(context);
    return AnimatedBuilder(
      animation: themeController,
      builder: (context, _) => MaterialApp(
        title: 'Salud ULV',
        debugShowCheckedModeBanner: false,
        // CAMBIO (paletas de color): los temas usan la paleta elegida.
        theme: AppTheme.lightFor(themeController.palette),
        darkTheme: AppTheme.darkFor(themeController.palette),
        themeMode: themeController.mode,

        // AppSkeletonConfig envuelve a tu responsiveAppBuilder
        builder: (context, child) => AppSkeletonConfig(
          child: responsiveAppBuilder(context, child),
        ),

        home: BlocConsumer<CheckAuthBloc, AuthState>(
          builder: (context, state) {
            return switch (state) {
              Authenticated() => const MainWrapper(fadeContentEdge: true,),
              Unauthenticated() => const SplashPage(),
              AuthInitial() => const SizedBox.shrink(),
              AuthState() => const SplashPage(),
            };
          },
          listener: (context, state) {
            if (state is! AuthInitial) {
              FlutterNativeSplash.remove();
            }
            // Sin sesión no deben llegar recordatorios. Lo elegido se conserva
            // por si solo venció la sesión.
            if (state is Unauthenticated) {
              unawaited(createMotivationReminderUseCase().cancelScheduled());
            }
          },
        ),
      ),
    );
  }
}
