// ============================================================
// PANTALLA DE TRACKING (Actividades)
// ============================================================
//
// CAMBIOS (rediseño de la pantalla y seguimiento del mapa):
// - DISEÑO: se quitó la hoja plegable (ExpandableSheet). Ahora el mapa ocupa
//   toda la pantalla con tarjetas translúcidas encima: arriba la tarjeta de
//   métricas (TrackingMetricsCard) y los botones del mapa (estilo y "mi
//   ubicación"); abajo el selector de ejercicio y el panel de controles
//   (TrackingBottomControls). Lo definen los widgets de
//   shared/widgets/exercise_traker_widgets.dart.
// - SEGUIMIENTO SUAVE: antes, en CADA cambio del cronómetro (cada segundo) se
//   pedía una ubicación nueva y se movía el mapa a zoom 18, de ahí los saltos y
//   que no se pudiera alejar. Ahora TrackingMapFollower recibe la ubicación de
//   cada segundo (el registro sigue igual) y desliza el marcador, la punta de
//   la ruta y la cámara cada 250 ms.
// - REENFOQUE: si la persona mueve el mapa (arrastrar, acercar, alejar), el
//   seguimiento se suspende y a los 5 s sin tocarlo vuelve a enfocarla,
//   conservando su zoom. El botón "mi ubicación" lo hace al instante.
// - Sin actividad el mapa se comporta como antes (se centra en la ubicación
//   actual a zoom 18).
// - BLOQUEO: no está aquí; lo hace MainWrapper (oculta la barra inferior,
//   impide deslizar a otras pestañas y bloquea "atrás" mientras haya una
//   actividad).
// - Se eliminaron el debugPrint de todos los puntos recorridos (se imprimía
//   la ruta completa cada segundo), la hoja y el botón flotante vacío.
// - MAPAS 3D (prueba): el listado de estilos del mapa incluye "3D · Vmap" y
//   "3D · MapLibre". Con uno de ellos el mapa lo dibuja Map3DWidget
//   (shared/widgets/map_3d.dart) en lugar de MapWidget, con la misma ruta, el
//   mismo seguimiento suave (TrackingMapFollower), la ubicación real y el
//   botón "mi ubicación". Si el motor 3D no puede cargar el mapa, la pantalla
//   vuelve sola al mapa normal y avisa. Al volver de 3D a un mapa plano, la
//   cámara se centra donde está la persona. Con un mapa 3D no se usa el
//   MapController de flutter_map (no hay FlutterMap montado): la cámara la
//   mueve Map3DController.
// - MAPA PREDETERMINADO: la pantalla abre con el mapa que la persona eligió en
//   Perfil > Mapa (MapPreferenceBloc) y lo sigue si lo cambia allí; con el
//   botón de estilos puede cambiarlo solo por ahora, sin tocar lo guardado.
// - MAPA 3D Y PESTAÑAS: un arrastre horizontal sobre un mapa 3D cambiaba de
//   pestaña. Mientras se muestra uno, esta pantalla avisa con
//   TrackingMapCapturesSwipesNotification y MainWrapper desactiva el
//   deslizamiento entre pestañas (la barra inferior sigue funcionando).
//
// La lógica de la sesión activa (iniciar, pausar, reanudar, guardar,
// descartar, ruta restaurada, aviso de detención automática) no cambió.
//
// CAMBIO (resumen antes de guardar): el botón ✓ ya no guarda directo, abre
// ActivityReviewPage (activity_review_page.dart), que guarda o descarta; al
// guardar se abre la imagen para compartir. Las actividades demasiado cortas
// se descartan solas, como antes. ExerciseSaved puede llegar sin punto final
// (actividad sin GPS).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_location_marker/flutter_map_location_marker.dart'
    show AlignOnUpdate;
import 'package:latlong2/latlong.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/location_usecases.dart';
import 'package:salud_ulv_app/src/core/usecase/location/get_current_position.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sensors/geolocator_sensor.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/tracking_map_follower.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/exercise_traker_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/exercise tracking/activity_review_page.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart'; // UC-208
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_event.dart'; // UC-208
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/location_bloc/location_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/location_bloc/location_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/location_bloc/location_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/offline_map_bloc/offline_map_cubit.dart'; // Mapas sin conexión
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/glass_surface.dart'; // Mapas sin conexión
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/map_preference_helpers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/tracking_lock.dart'
    show TrackingMapCapturesSwipesNotification;

class ExerciseTrackerMainPage extends StatelessWidget {
  const ExerciseTrackerMainPage({super.key, this.currentLocationUseCase});

  /// Cómo se obtiene la ubicación actual. Por defecto, el GPS del teléfono; es
  /// un parámetro para que las pruebas puedan darle una ubicación fija.
  final IGetUserCurrentLocation? currentLocationUseCase;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => GetCurrentLocationBloc(
            currentLocation:
                currentLocationUseCase ??
                GetUserCurrentPosition(GeolocatorSensor()),
          ),
        ),
      ],

      child: _ExerciseTrackerMainPage(),
    );
  }
}

class _ExerciseTrackerMainPage extends StatefulWidget {
  const _ExerciseTrackerMainPage();

  @override
  State<_ExerciseTrackerMainPage> createState() =>
      _ExerciseTrackerMainPageState();
}

class _ExerciseTrackerMainPageState extends State<_ExerciseTrackerMainPage> {
  final MapController _mapController = MapController();
  MapStyle _mapStyle = MapStyle.normal;

  // MAPAS SIN CONEXIÓN: sin red, si el estilo elegido quedaría en blanco y hay
  // una zona guardada que cubre a la persona, se muestra el 3D plano de
  // MapLibre (que lee lo guardado) hasta que vuelva la conexión. No cambia el
  // estilo elegido (_mapStyle): solo lo que se dibuja (_shownStyle).
  bool _offlineFallback = false;

  // true si el 3D de respaldo no pudo cargar: no se vuelve a intentar hasta
  // que cambie la conexión.
  bool _offlineFallbackFailed = false;

  MapStyle get _shownStyle =>
      _offlineFallback ? MapStyle.maplibre3D : _mapStyle;

  // Cámara del mapa 3D (el equivalente a _mapController cuando el estilo es 3D).
  final Map3DController _map3dController = Map3DController();

  // true al volver de un mapa 3D a uno plano: el FlutterMap se crea de nuevo
  // con la cámara en su valor inicial y, al estar listo, hay que llevarla a
  // donde está la persona.
  bool _recenter2DOnReady = false;

  // Desliza el marcador y la cámara entre las ubicaciones de cada segundo y
  // decide cuándo seguir al usuario (ver tracking_map_follower.dart).
  final TrackingMapFollower _follower = TrackingMapFollower();

  LatLng? _initialLocation;
  LatLng? startPoint;
  LatLng? endPoint;
  final points = <LatLng>[];

  // UC-202: la ruta retomada (actividad que siguió con la app cerrada) se
  // dibuja una sola vez por actividad.
  bool _routeRestored = false;

  // Alto de los controles de abajo (selector + panel). El mapa sube su
  // atribución (obligatoria) por encima de ellos para que no quede tapada.
  final GlobalKey _controlsKey = GlobalKey();
  final ValueNotifier<double> _controlsHeight = ValueNotifier<double>(0);

  void _measureControls() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _controlsKey.currentContext?.findRenderObject();
      if (box is RenderBox && box.hasSize) {
        _controlsHeight.value = box.size.height;
      }
    });
  }

  // "Mi ubicación": con una actividad en curso vuelve a seguir al usuario (ya,
  // sin esperar los 5 s); sin actividad pide la ubicación actual y centra el
  // mapa en ella (el listener de GetCurrentLocationBloc la dibuja).
  void _focusUser() {
    if (_follower.isActive) {
      _follower.recenter();
      return;
    }
    // Sin el botón "Obtener ubicación", este es el único reintento: si falla se
    // avisa (solo cuando la persona lo pidió, no en cada recarga automática).
    _userAskedForLocation = true;
    context.read<GetCurrentLocationBloc>().add(GetCurrentLocation());
  }

  // true entre que la persona toca "mi ubicación" y llega la respuesta.
  bool _userAskedForLocation = false;

  // El mapa avisa de cada cambio de cámara; solo importan los que hace la
  // persona con la mano (arrastrar, acercar, alejar).
  void _onMapPositionChanged(MapCamera camera, bool hasGesture) {
    if (hasGesture) _follower.userInteracted();
  }

  // Dónde está la persona según lo último que se sabe: la posición que se
  // muestra en vivo, el último punto de la ruta o la ubicación inicial.
  LatLng? _lastKnownPosition() =>
      _follower.displayed ?? (points.isNotEmpty ? points.last : _initialLocation);

  // Los mapas 3D no compiten por el gesto con el PageView de las pestañas: un
  // arrastre horizontal sobre el mapa cambiaría de pestaña. MainWrapper
  // desactiva el deslizamiento mientras esta pantalla muestre un mapa 3D.
  void _notifyMapCapturesSwipes() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      TrackingMapCapturesSwipesNotification(_shownStyle.is3D).dispatch(context);
    });
  }

  // Cambio de estilo desde el listado de mapas (planos y 3D) o desde Perfil >
  // Mapa.
  void _onMapStyleChanged(MapStyle style) {
    if (style == _mapStyle) return;
    setState(() {
      _recenter2DOnReady = _mapStyle.is3D && !style.is3D;
      _mapStyle = style;
    });
    _notifyMapCapturesSwipes();
  }

  // Un mapa plano recién creado vuelve a su cámara inicial; si se llegó de un
  // mapa 3D se lleva a donde está la persona (la primera vez no hace nada).
  void _onMap2DReady() {
    if (!_recenter2DOnReady) return;
    _recenter2DOnReady = false;

    final target = _lastKnownPosition();
    if (target == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _shownStyle.is3D) return;
      if (_follower.isActive) {
        // En vivo la cámara la anima la capa de ubicación y pisaría un move():
        // el zoom se le pide por su canal de alineación.
        _follower.recenter(zoom: 18);
      } else {
        _mapController.move(target, 18);
      }
    });
  }

  // MAPAS SIN CONEXIÓN · decide si se usa el mapa guardado en lugar del elegido.
  void _syncOfflineFallback() {
    if (!mounted) return;
    final offline = context.read<OfflineMapCubit>().state;
    final position = _lastKnownPosition();

    final want =
        offline.supported &&
        !offline.online &&
        _mapStyle != MapStyle.maplibre3D &&
        !_offlineFallbackFailed &&
        position != null &&
        offline.covers(position.latitude, position.longitude);
    if (want == _offlineFallback) return;

    setState(() {
      _offlineFallback = want;
      // Al volver a un mapa plano se crea de nuevo: hay que llevarlo a donde
      // está la persona.
      _recenter2DOnReady = !want && !_mapStyle.is3D;
    });
    _notifyMapCapturesSwipes();
    if (want) {
      CustomSnackBar.show(
        context,
        message: 'Sin conexión: se usa el mapa guardado de esta zona',
      );
    }
  }

  // MAPAS SIN CONEXIÓN · la persona está en [point]: si hay red y no hay zona
  // guardada cerca, el cubit guarda una (en segundo plano, sin avisos).
  void _offlineCheck(LatLng? point, {bool force = false}) {
    if (point == null || !mounted) return;
    final offline = context.read<OfflineMapCubit>();
    unawaited(offline.onPosition(point.latitude, point.longitude, force: force));
    if (!offline.state.online) _syncOfflineFallback();
  }

  // Botón "Guardar esta zona".
  void _saveOfflineZone() {
    final point = _lastKnownPosition();
    unawaited(
      context.read<OfflineMapCubit>().saveZoneHere(
        point?.latitude,
        point?.longitude,
      ),
    );
  }

  // Avisos del guardado manual.
  void _showOfflineNotice(OfflineMapState state) {
    final megabytes = state.noticeBytes / (1024 * 1024);
    final message = switch (state.notice) {
      OfflineMapNotice.saved =>
        megabytes > 0
            ? 'Zona guardada para usar sin conexión (${megabytes.toStringAsFixed(1)} MB)'
            : 'Zona guardada para usar sin conexión',
      OfflineMapNotice.alreadySaved => 'Esta zona ya está guardada',
      OfflineMapNotice.needsConnection =>
        'Necesitas conexión para guardar la zona',
      OfflineMapNotice.needsLocation =>
        'Aún no hay ubicación para guardar la zona',
      OfflineMapNotice.failed => 'No se pudo guardar la zona. Inténtalo de nuevo.',
      OfflineMapNotice.deleted || OfflineMapNotice.none => null,
    };
    if (message == null) return;
    if (state.notice == OfflineMapNotice.failed ||
        state.notice == OfflineMapNotice.needsConnection) {
      CustomSnackBar.showError(context, message);
    } else {
      CustomSnackBar.show(context, message: message);
    }
  }

  // El motor 3D no pudo cargar el mapa (sin conexión, servidor caído...): se
  // vuelve al mapa normal, que además tiene caché de teselas, y se avisa.
  void _onMap3DUnavailable(String reason) {
    if (!mounted || !_shownStyle.is3D) return;

    // Era el 3D de respaldo sin conexión: no es el estilo de la persona, así
    // que no se toca; solo se deja de usar el respaldo.
    if (_offlineFallback) {
      setState(() {
        _offlineFallback = false;
        _offlineFallbackFailed = true;
        _recenter2DOnReady = !_mapStyle.is3D;
      });
      _notifyMapCapturesSwipes();
      return;
    }

    final failed = _mapStyle;
    setState(() {
      _recenter2DOnReady = true;
      // El mapa plano que corresponde: satélite si el 3D era satelital.
      _mapStyle = _mapStyle.flatFallback;
    });
    _notifyMapCapturesSwipes();
    showMap3DUnavailableMessage(
      context,
      reason,
      onRetry: () {
        if (mounted) _onMapStyleChanged(failed);
      },
    );
  }

  // UC-202: si la actividad se retomó al reabrir la app, trae el recorrido que
  // ya llevaba para que el mapa no empiece de cero. Devuelve true si cambió la
  // ruta (quien llama decide si necesita setState).
  bool _applyRestoredRoute(ActiveExerciseState state) {
    final route = state.restoredRoute;
    if (_routeRestored || route == null || route.isEmpty) return false;

    _routeRestored = true;
    startPoint ??= LatLng(route.first.latitude, route.first.longitude);
    points.insertAll(0, [
      for (final point in route) LatLng(point.latitude, point.longitude),
    ]);
    return true;
  }

  // Mientras el último tramo se dibuja aparte (avanza junto al marcador), la
  // ruta principal llega hasta la penúltima ubicación; si no, el tramo se
  // vería dos veces y la punta saltaría cada segundo.
  List<LatLng> _routeForMap() {
    final hasLiveSegment =
        _follower.isActive && _follower.liveSegment.value.isNotEmpty;
    if (!hasLiveSegment || points.length < 2) return points;
    return points.sublist(0, points.length - 1);
  }

  @override
  void initState() {
    super.initState();

    // Mapa predeterminado (Perfil > Mapa): la pantalla abre con el mapa que la
    // persona eligió; con el botón de estilos puede cambiarlo solo por ahora.
    _mapStyle = preferredMapStyle(context);
    _notifyMapCapturesSwipes();

    context.read<GetCurrentLocationBloc>().add(GetCurrentLocation());

    // UC-208: trae las metas de la cuenta actual (se muestran en la tarjeta).
    context.read<ExerciseGoalsBloc>().add(const LoadExerciseGoalsEvent());

    // UC-202: la pantalla puede abrirse después de que el bloc ya retomó la
    // actividad; el listener solo ve los cambios posteriores.
    final current = context.read<ExerciseTrackingBloc>().state;
    if (current is ActiveExerciseState) {
      _applyRestoredRoute(current);
      _follower.start();
    }

    _measureControls();
  }

  @override
  void dispose() {
    _follower.dispose();
    _controlsHeight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;

    return Scaffold(
      backgroundColor: context.colors.background,

      body: MultiBlocProvider(
        providers: [
          BlocListener<ExerciseTrackingBloc, ExerciseTrackingState>(
            listener: (context, state) {
              final isActive = state is ActiveExerciseState;

              // El seguimiento del usuario empieza con la actividad y termina
              // con ella (guardar, descartar o detención automática).
              if (isActive && !_follower.isActive) {
                _offlineCheck(_lastKnownPosition(), force: true);
                _follower.start(from: _initialLocation);
              } else if (!isActive && _follower.isActive) {
                _follower.stop();
              }

              // Sin actividad se vuelve a pedir la ubicación para centrar el
              // mapa. Durante la actividad ya NO se pide cada segundo: la
              // cámara la lleva el seguimiento.
              if (!isActive) {
                context.read<GetCurrentLocationBloc>().add(
                  GetCurrentLocation(),
                );
              }

              // UC-202: retoma el recorrido de una actividad que siguió con la
              // app cerrada.
              if (state is ActiveExerciseState && _applyRestoredRoute(state)) {
                setState(() {});
              }

              if (state is TrackingExercise) {
                var routeChanged = false;
                if (state.startLocation != null && startPoint == null) {
                  startPoint = LatLng(
                    state.startLocation!.latitude,
                    state.startLocation!.longitude,
                  );
                  routeChanged = true;
                }

                if (state.currentLocation != null) {
                  final newPoint = LatLng(
                    state.currentLocation!.latitude,
                    state.currentLocation!.longitude,
                  );
                  final isNewPoint =
                      points.isEmpty ||
                      points.last.latitude != newPoint.latitude ||
                      points.last.longitude != newPoint.longitude;
                  if (isNewPoint) {
                    points.add(newPoint);
                    _offlineCheck(newPoint);
                    // La ubicación de cada segundo se registra tal cual; el
                    // seguimiento solo desliza lo que se ve entre una y otra.
                    _follower.onFix(newPoint);
                    routeChanged = true;
                  }
                }

                if (routeChanged) setState(() {});
              }

              if (state is ExerciseSaved) {
                // CAMBIO: sin GPS no hay punto final que dibujar.
                final end = state.endLocation;
                if (end != null) {
                  setState(() {
                    endPoint = LatLng(end.latitude, end.longitude);

                    points.add(endPoint!);
                  });
                }
              }

              if (state is ExerciseDiscarded || state is ExerciseInitial) {
                setState(() {
                  startPoint = null;
                  endPoint = null;
                  points.clear();
                  _routeRestored = false; // UC-202
                });
              }

              if (state is ExerciseSaved) {
                CustomSnackBar.show(context, message: "Actividad guardada");
              }

              if (state is ExerciseDiscarded) {
                CustomSnackBar.show(context, message: "Actividad descartada");
              }

              // UC-202: la actividad se detuvo sola (inactividad larga o cambio
              // de día), incluso si ocurrió con la app cerrada.
              if (state is ExerciseAutoStopped) {
                CustomSnackBar.show(context, message: state.message);
              }

              if (state is ExerciseError) {
                CustomSnackBar.showError(context, state.message);
              }

              if (state is ExercisePermissionsDenied) {
                // CAMBIO (rediseño de avisos): antes pasaba el color rojo a
                // CustomSnackBar.show; ahora es un aviso de error con botón.
                CustomSnackBar.showError(
                  context,
                  state.message,
                  action: state.canOpenSettings
                      ? SnackBarAction(
                          label: 'Abrir ajustes',
                          onPressed: () => context
                              .read<ExerciseTrackingBloc>()
                              .add(OpenExercisePermissionSettingsEvent()),
                        )
                      : null,
                );
              }
            },
          ),

          // Mapa predeterminado (Perfil > Mapa): si la persona lo cambia (o
          // termina de leerse al abrir la app), el mapa lo sigue.
          ?mapPreferenceBlocListener(context, onChanged: _onMapStyleChanged),

          // Mapas sin conexión: avisos del botón y cambio al mapa guardado
          // cuando se pierde o vuelve la conexión.
          BlocListener<OfflineMapCubit, OfflineMapState>(
            listenWhen: (previous, current) =>
                previous.noticeId != current.noticeId,
            listener: (context, state) => _showOfflineNotice(state),
          ),
          BlocListener<OfflineMapCubit, OfflineMapState>(
            listenWhen: (previous, current) =>
                previous.online != current.online ||
                previous.zones != current.zones ||
                previous.supported != current.supported,
            listener: (context, state) {
              // Si cambia la conexión se vuelve a probar el 3D de respaldo.
              _offlineFallbackFailed = false;
              _syncOfflineFallback();
            },
          ),
        ],

        child: Stack(
          children: [
            // ───────── Mapa ─────────
            Positioned.fill(
              child: BlocListener<GetCurrentLocationBloc, LocationState>(
                listener: (context, state) {
                  if (state is CurrentLocationLoaded) {
                    final location = LatLng(
                      state.currentLocation.latitude,
                      state.currentLocation.longitude,
                    );
                    setState(() => _initialLocation = location);
                    _offlineCheck(location);

                    // Con una actividad en curso la cámara la lleva el
                    // seguimiento: moverla aquí la devolvería a zoom 18.
                    if (!_follower.isActive) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!mounted) return;
                        // Con un mapa 3D no hay FlutterMap: mover su
                        // controlador fallaría, la cámara es la del 3D.
                        if (_shownStyle.is3D) {
                          _map3dController.moveTo(
                            location,
                            zoom: map3DDefaultZoom,
                          );
                        } else {
                          _mapController.move(location, 18);
                        }
                      });
                    }
                  }

                  if (state is LocationError) {
                    CustomSnackBar.showError(context, state.message);
                  } else if (state is LocationUnavailable &&
                      _userAskedForLocation) {
                    CustomSnackBar.showError(
                      context,
                      'Ubicación actual no disponible',
                    );
                  }

                  // Cualquier respuesta cierra la petición de la persona.
                  if (state is! LocationLoading) _userAskedForLocation = false;
                },
                child: BlocBuilder<GetCurrentLocationBloc, LocationState>(
                  builder: (context, locationState) {
                    if (_initialLocation == null &&
                        (locationState is LocationInitial ||
                            locationState is LocationLoading)) {
                      return ColoredBox(
                        color: context.colors.background,
                        child: const Center(child: CircularProgressIndicator()),
                      );
                    }

                    // Si no hay ubicación (sin permiso, sin señal) ya NO se
                    // muestra el botón "Obtener ubicación" sobre un fondo
                    // vacío: el mapa se dibuja igual en su posición
                    // predeterminada y se centra solo cuando llega la
                    // ubicación. Para reintentar está el botón de "mi
                    // ubicación" de arriba a la derecha.
                    return ListenableBuilder(
                      listenable: Listenable.merge([
                        _follower.following,
                        _controlsHeight,
                      ]),
                      builder: (context, _) {
                        final following = _follower.following.value;
                        final live = _follower.isActive;

                        // La atribución queda sobre los controles: su alto, el
                        // margen de abajo y, con la barra de navegación
                        // oculta, el área segura del dispositivo.
                        final attributionPadding =
                            _controlsHeight.value +
                            spacing.sm * 2 +
                            (live ? MediaQuery.paddingOf(context).bottom : 0);

                        // Estilos 3D: los dibuja Map3DWidget con lo mismo que
                        // recibe el mapa plano (ruta, tramo en vivo, seguimiento
                        // suave y ubicación real). La llave por estilo crea un
                        // mapa nuevo al cambiar de motor.
                        final shownStyle = _shownStyle;
                        if (shownStyle.is3D) {
                          return Map3DWidget(
                            key: ValueKey(shownStyle),
                            style: shownStyle,
                            controller: _map3dController,
                            initialCenter: _lastKnownPosition(),
                            startPoint: startPoint,
                            endPoint: endPoint,
                            routePoints: _routeForMap(),
                            // En vivo el marcador sale del seguimiento; sin
                            // actividad, de la ubicación del dispositivo.
                            positionStream: live ? _follower.positions : null,
                            alignRequests: live ? _follower.alignRequests : null,
                            following: live && following,
                            liveSegment: live ? _follower.liveSegment : null,
                            onUserInteraction: _follower.userInteracted,
                            onUnavailable: _onMap3DUnavailable,
                            // Un mapa guardado sin conexión no se abandona
                            // porque falte alguna tesela.
                            watchConnection:
                                !_offlineFallback &&
                                (shownStyle != MapStyle.maplibre3D ||
                                    context.read<OfflineMapCubit>().state.online),
                            attributionBottomPadding: attributionPadding,
                          );
                        }

                        return MapWidget(
                          initialCenter: _initialLocation,
                          startPoint: startPoint,
                          routePoints: _routeForMap(),
                          endPoint: endPoint,
                          mapController: _mapController,
                          mapStyle: shownStyle,
                          // En vivo el marcador y la cámara salen del
                          // seguimiento; sin actividad, del mapa de siempre.
                          positionStream: live ? _follower.positions : null,
                          alignPositionStream: live
                              ? _follower.alignRequests
                              : null,
                          alignPositionOnUpdate: following
                              ? AlignOnUpdate.always
                              : AlignOnUpdate.never,
                          liveSegment: live ? _follower.liveSegment : null,
                          liveUpdateInterval: _follower.tickInterval,
                          onPositionChanged: _onMapPositionChanged,
                          mapReady: _onMap2DReady,
                          attributionBottomPadding: attributionPadding,
                        );
                      },
                    );
                  },
                ),
              ),
            ),

            // ───────── Arriba: métricas y botones del mapa ─────────
            Positioned(
              top: MediaQuery.paddingOf(context).top + spacing.sm,
              left: spacing.md,
              right: spacing.md,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const TrackingMetricsCard(),
                  SizedBox(height: spacing.sm),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_offlineFallback) ...[
                          const _OfflineMapChip(),
                          SizedBox(height: spacing.sm),
                        ],
                        MapStyleButton(
                          selectedStyle: _mapStyle,
                          borderRadius: BorderRadius.circular(14),
                          glass: true,
                          onStyleChanged: _onMapStyleChanged,
                        ),
                        SizedBox(height: spacing.sm),
                        ValueListenableBuilder<bool>(
                          valueListenable: _follower.following,
                          builder: (context, following, _) => MapActionButton(
                            icon: following
                                ? Icons.my_location_rounded
                                : Icons.location_searching_rounded,
                            highlighted: following,
                            glass: true,
                            tooltip: 'Centrar en mi ubicación',
                            onPressed: _focusUser,
                          ),
                        ),
                        // Mapas sin conexión: guarda la zona alrededor de la
                        // persona; durante la descarga (también la automática)
                        // muestra el avance. Se oculta si el teléfono no puede.
                        BlocBuilder<OfflineMapCubit, OfflineMapState>(
                          buildWhen: (previous, current) =>
                              previous.supported != current.supported ||
                              previous.downloading != current.downloading ||
                              previous.progress != current.progress,
                          builder: (context, offline) {
                            if (!offline.supported) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: EdgeInsets.only(top: spacing.sm),
                              child: MapActionButton(
                                icon: Icons.download_for_offline_outlined,
                                glass: true,
                                tooltip: 'Guardar esta zona para usar sin conexión',
                                progress: offline.downloading
                                    ? (offline.progress ??
                                          MapActionButton.indeterminateProgress)
                                    : null,
                                onPressed: _saveOfflineZone,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ───────── Abajo: selector de ejercicio y controles ─────────
            // Con una actividad MainWrapper oculta la barra inferior y esta
            // pantalla crece hasta el borde: el panel baja con ella y respeta
            // el área segura del dispositivo.
            BlocSelector<ExerciseTrackingBloc, ExerciseTrackingState, bool>(
              selector: (state) => state is ActiveExerciseState,
              builder: (context, active) => AnimatedPositioned(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                left: spacing.md,
                right: spacing.md,
                bottom:
                    spacing.sm +
                    (active ? MediaQuery.paddingOf(context).bottom : 0),
                // Avisa cuando cambia el alto de los controles (el selector
                // aparece y desaparece) para subir la atribución del mapa.
                child: NotificationListener<SizeChangedLayoutNotification>(
                  onNotification: (_) {
                    _measureControls();
                    return false;
                  },
                  child: SizeChangedLayoutNotifier(
                    key: _controlsKey,
                    // CAMBIO: ✓ abre el resumen antes de guardar.
                    child: TrackingBottomControls(
                      onFinish: () => finishActivity(context),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Aviso fijo mientras se muestra el mapa guardado por falta de conexión.
class _OfflineMapChip extends StatelessWidget {
  const _OfflineMapChip();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return GlassSurface(
      radius: 14,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm + spacing.xs,
        vertical: spacing.sm - spacing.xxs,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.wifi_off, size: context.iconSize.sm, color: colors.textPrimary),
          // SizedBox(width: spacing.xs + spacing.xxs),
          // Text(
          //   'Sin conexión · mapa guardado',
          //   style: TextStyle(
          //     color: colors.textPrimary,
          //     fontSize: context.fontsSize.details,
          //     fontWeight: FontWeight.w500,
          //   ),
          // ),
        ],
      ),
    );
  }
}
