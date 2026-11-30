// CAMBIO (envío de antropométricos): esta pantalla ya no envía datos ni escucha
// la conexión. El envío y su aviso están en AnthroSyncNotice (main_wrapper.dart)
// y anthro_sync_service.dart: al abrir la app, a las 12 am y al guardar los
// datos avanzados.
//
// CAMBIO (frase de bienvenida): el "¡Hola, …!" ahora es HomeGreeting
// (home_greeting.dart), que muestra debajo una frase al azar por cada apertura
// de la app desde cero (welcome_messages.dart).
//
// CAMBIO (actividad reciente): "Caminata reciente" (pasos, mapa y gráfica) se
// reemplazó por RecentActivitiesSection (recent_activities_section.dart).
//
// CAMBIO (encabezado con degradado): el saludo y el avatar pasaron a
// _HomeHeader, sobre BrandHeader (degradado de la paleta y logo en blanco). El
// encabezado queda fijo y cubre la barra de estado; debajo se desplaza el resto.
//
// CAMBIO (foto de perfil): el avatar del encabezado muestra la foto que la
// persona eligió en Perfil; sin foto, las iniciales como antes.
//
// CAMBIO (UC-209, racha): sobre la actividad reciente va la tarjeta de racha y
// resumen de la semana (StreakSection.week); no aparece sin actividades.

import 'package:salud_ulv_app/src/core/data/source/local/sqflite/cycling_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/running_repo.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_recent_activities.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_event.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/recent_activities_section.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/home_greeting.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/welcome_messages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/get_recent_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/auth/logout_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/profile/get_profile_info_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/profile/get_user_name.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/anthro_records_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/animations.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/listviews.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/data/source/token/token_storage.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/member_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/user_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/walk_repo.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/auth_bloc/auth_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/auth_bloc/auth_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_bloc/profile_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_bloc/profile_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_bloc/profile_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/register_anthro_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/profile_page.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_photo_bloc/profile_photo_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_photo_bloc/profile_photo_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_photo_bloc/profile_photo_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/profile_avatar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/brand_header.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/streak_widgets.dart';
// UC-202 · Fase 2: progreso de hoy con el registro automático activado
import 'package:salud_ulv_app/src/core/data/source/local/preferences/exercise_preferences_store.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_today_walk_totals.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/walk_recording_mode_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/today_walk_totals_bloc/today_walk_totals_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/today_walk_totals_bloc/today_walk_totals_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_event.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/auto_walk_today_card.dart';
import 'package:salud_ulv_app/src/features/services/auto_recording_permission_service.dart';
import 'package:salud_ulv_app/src/features/services/exercise_permission_service.dart';

class MemberHomePage extends StatelessWidget {
  const MemberHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        // Logout
        BlocProvider(
          create: (context) => GetUserNameBloc(
            getUserName: GetUserNameUseCase(
              currentUserSession: CurrentUserSession(),
              userLocalRepo: UserLocalRepo(),
            ),
          ),
        ),

        BlocProvider(
          create: (context) =>
              LogoutBloc(logoutUseCase: LogoutUsecase(TokenStorage())),
        ),

        BlocProvider(
          create: (context) => GetProfileInfoBloc(
            getUserInfoUsecase: GetProfileInfoUsecase(
              UserLocalRepo(),
              CurrentUserSession(),
              MemberLocalRepo(),
            ),
          ),
        ),

        // CAMBIO (actividad reciente): la última de cada ejercicio.
        BlocProvider(
          create: (context) => ExerciseGetRecentActivitiesBloc(
            recentActivitiesUseCase: GetRecentActivitiesUseCase([
              WalkRepo(),
              RunningRepo(),
              CyclingRepo(),
            ], CurrentUserSession()),
          ),
        ),

        BlocProvider(
          create: (context) => GetAnthroRecentBloc(
            getRecentAnthroUsecase: GetRecentAnthroUsecase(
              AnthroLocalStorage(),
              CurrentUserSession(),
            ),
          ),
        ),

        // UC-202 · Fase 2: modo de registro (para saber si mostrar el progreso
        // automático) y lo guardado hoy.
        BlocProvider(
          create: (context) => WalkRecordingModeBloc(
            useCase: WalkRecordingModeUseCase(
              preferences: const ExercisePreferencesStore(),
              permissions: AutoRecordingPermissionService(
                ExercisePermissionService(),
              ),
              recorder: context.read<IAutoRecordable>(),
            ),
          )..add(LoadWalkRecordingModeEvent()),
        ),

        BlocProvider(
          create: (context) => TodayWalkTotalsBloc(
            useCase: GetTodayWalkTotalsUseCase(
              WalkRepo(),
              CurrentUserSession(),
            ),
          )..add(LoadTodayWalkTotalsEvent()),
        ),
      ],
      child: const _MemberHomePage(),
    );
  }
}

class _MemberHomePage extends StatefulWidget {
  const _MemberHomePage();

  @override
  State<_MemberHomePage> createState() => _MemberHomePageState();
}

class _MemberHomePageState extends State<_MemberHomePage> {
  @override
  void initState() {
    super.initState();

    context.read<GetUserNameBloc>().add(GetUserNameEvent());
    _loadRecentActivities();
    // La meta del anillo de cada tarjeta (por si cambió la cuenta).
    context.read<ExerciseGoalsBloc>().add(const LoadExerciseGoalsEvent());
    // Foto de perfil del avatar del encabezado.
    context.read<ProfilePhotoBloc>().add(const LoadProfilePhotosEvent());

    context.read<GetAnthroRecentBloc>().add(AnthroGetRecentEvent());
  }

  void _loadRecentActivities() {
    context.read<ExerciseGetRecentActivitiesBloc>().add(
      ExerciseGetRecentActivitiesEvent(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
    
      body: SafeArea(
        // El encabezado cubre la barra de estado.
        top: false,
        bottom: true,

        child: MultiBlocListener(
          listeners: [
            BlocListener<ExerciseGetRecentActivitiesBloc, ExerciseState>(
              listener: (context, state) {
                if (state is ExerciseError) {
                  CustomSnackBar.showError(context, state.message);
                }
              },
            ),

            BlocListener<GetAnthroRecentBloc, AnthroState>(
              listener: (context, state) {
                if (state is AnthroError) {
                  CustomSnackBar.showError(context, state.message);
                }
              },
            ),
    
            // BlocListener<GetUserNameBloc, ProfileState>(
            //   listener: (context, state) {
            //     if(state is ){
            //       ScaffoldMessenger.of(context).showSnackBar(
            //         SnackBar(
            //           behavior: .floating,
            //           backgroundColor: context.colors.success  ,
            //           content: Text('Datos antropométricos compartidos con Salud ULV'))
            //         );
            //     }
            //   }
            // ),
            // UC-207 (cambio): se quitó el aviso de "Actividades físicas
            // sincronizadas"; la confirmación del envío semanal llega como
            // notificación, con la fecha de inicio y fin de los registros.
          ],
    
          child: Column(
            children: [
              const _HomeHeader(),
              Expanded(
                child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.all(context.spacing.md),

              child: SizedBox(
                width: double.infinity,
                child: Column(
                // mainAxisAlignment: .center,
                // crossAxisAlignment: .stretch,
                children: [
                  // UC-202 · Fase 2: progreso de hoy (solo con registro automático)
                  const AutoWalkTodayCard(),
    
                  SizedBox(height: context.spacing.lg),

                  // UC-209: racha y resumen de la semana.
                  StreakSection.week(bottomSpacing: context.spacing.lg),

                  // CAMBIO: reemplaza "Caminata reciente" (mapa y gráfica,
                  // que siguen en Progreso > Caminatas).
                  const RecentActivitiesSection(),
    
                  SizedBox(height: context.spacing.lg),
    
                  // BlocBuilder<GetAnthroRecentBloc, AnthroState>(
                  //   builder: (context, state) {
                  //     if (state is AuthLoading) {
                  //       return const CircularProgressIndicator();
                  //     }
    
                  //     if (state is AnthroRecentLoaded) {
                  //       if (state.data == null) {
                  //         return Column(
                  //           children: [
                  //             // SizedBox(height: context.spacing.md),
                  //             CustomTextWidget(
                  //               label:
                  //                   "¿Quieres ver tus antropométricos recientes?",
                  //               fontSize: context.fontsSize.body,
                  //               fontWeight: FontWeight.w700,
                  //             ),
                  //             SizedBox(height: context.spacing.md),
    
                  //             // CustomTextWidget(
                  //             //   label:
                  //             //       "Agrega una caminata visualizar tu progreso personal",
                  //             //   fontSize: context.fontsSize.body,
                  //             // ),
                  //             // SizedBox(height: context.spacing.lg),
                  //             SimpleButton(
                  //               label: "Agregar antropométricos",
                  //               textColor: context.colors.onSecondary,
                  //               color: context.colors.secondary,
                  //               onPressed: () => Navigator.push(
                  //                 context,
                  //                 MaterialPageRoute(
                  //                   builder: (context) =>
                  //                       RegisterAnthroPage(),
                  //                 ),
                  //               ),
                  //             ),
                  //           ],
                  //         );
                  //       }
    
                  //       return Column(
                  //         crossAxisAlignment: .start,
    
                  //         children: [
                  //           Row(
                  //             // crossAxisAlignment: .stretch,
                  //             mainAxisAlignment: .spaceBetween,
                  //             children: [
                  //               CustomTextWidget(
                  //                 label: "Antropometría reciente",
                  //                 fontSize: context.fontsSize.body,
                  //                 fontWeight: FontWeight.w700,
                  //               ),
    
                  //               // SizedBox(width: context.spacing.xxl,),
                  //               SimpleButton(
                  //                 label: "Ver más",
                  //                 fontSize: context.fontsSize.details,
                  //                 color: context.colors.surface,
                  //                 // borderColor: context.colors.textPrimary,
                  //                 onPressed: () => Navigator.push(
                  //                   context,
                  //                   MaterialPageRoute(
                  //                     builder: (context) =>
                  //                         const AnthroRecordsPage(),
                  //                   ),
                  //                 ),
                  //               ),
                  //             ],
                  //           ),
    
                  //           // SizedBox(height: context.spacing.md),
                  //           GestureDetector(
                  //             onLongPress: () => Navigator.push(
                  //               context,
                  //               MaterialPageRoute(
                  //                 builder: (context) =>
                  //                     const AnthroRecordsPage(),
                  //               ),
                  //             ),
                  //             child: AutoScrollAnimation(
                  //               // enabled: true,
                  //               // speed: 10,
                  //               builder: (context, controller) => CustomListView(
                  //                 controller: controller,
                  //                 widgets: [
                  //                   GridDataTile(
                  //                     icon: FontAwesomeIcons.person,
                  //                     iconColor: context.colors.secondary,
                  //                     label: "Altura",
                  //                     data: "${(state.data!.height) / 100}",
                  //                     sufix: 'm',
                  //                   ),
    
                  //                   GridDataTile(
                  //                     icon: FontAwesomeIcons.weightScale,
                  //                     iconColor: context.colors.secondary,
                  //                     label: "Peso",
                  //                     // data: '${walk.duration!.inHours}:${walk.duration!.inMinutes / 60}:${walk.duration!.inSeconds / 60}',
                  //                     data: state.data!.weight.toString(),
                  //                     sufix: 'kg',
                  //                   ),
    
                  //                   GridDataTile(
                  //                     icon: FontAwesomeIcons.dumbbell,
                  //                     iconColor: context.colors.secondary,
                  //                     label: "SMM",
                  //                     data: state.data!.smm.toString(),
                  //                     sufix: 'kg',
                  //                   ),
    
                  //                   GridDataTile(
                  //                     icon: FontAwesomeIcons.weightHanging,
                  //                     iconColor: context.colors.secondary,
                  //                     label: "M. Grasa",
                  //                     data: state.data!.fatMass.toString(),
                  //                     sufix: 'kg',
                  //                   ),
    
                  //                   GridDataTile(
                  //                     icon: FontAwesomeIcons.percent,
                  //                     iconColor: context.colors.secondary,
                  //                     label: "Grasa ",
                  //                     data: state.data!.bodyFatPercentage
                  //                         .toString(),
                  //                     sufix: '%',
                  //                   ),
    
                  //                   GridDataTile(
                  //                     icon: FontAwesomeIcons.weightScale,
                  //                     iconColor: context.colors.secondary,
                  //                     label: "IMC",
                  //                     data: state.data!.bmi.toString(),
                  //                     sufix: 'kg/m²',
                  //                   ),
    
                  //                   GridDataTile(
                  //                     icon: FontAwesomeIcons.rulerHorizontal,
                  //                     iconColor: context.colors.secondary,
                  //                     label: "ICC",
                  //                     data: state.data!.whr.toString(),
                  //                     // sufix: '',
                  //                   ),
                  //                 ],
                  //               ),
                  //             ),
                  //           ),
                  //         ],
                  //       );
                  //     }
    
                  //     return const SizedBox();
                  //   },
                  // ),
                ],
                ),
              ),
            ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Saludo y avatar (abre Perfil) sobre el encabezado con degradado.
class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = brandHeaderForeground(context);
    final avatarSize = context.iconSize.xl + 20;

    return BrandHeader(
      child: BlocBuilder<GetUserNameBloc, ProfileState>(
        builder: (context, state) {
          // Mientras carga, el encabezado ya ocupa su lugar.
          if (state is! UserNameLoaded) return SizedBox(height: avatarSize);

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // CAMBIO: saludo con frase de bienvenida debajo. Expanded para
              // que la frase baje de línea sin empujar el avatar.
              Expanded(
                child: HomeGreeting(
                  firstName: state.name[0],
                  message: sessionWelcomeMessage,
                  color: foreground,
                  accentColor: isDark ? foreground : colors.primary,
                ),
              ),
              SizedBox(width: context.spacing.md),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ProfileMainPage(),
                    ),
                  ).then((_) {
                    // UC-202 · Fase 2: en Perfil pudo cambiar el modo de
                    // registro.
                    if (!context.mounted) return;
                    context.read<WalkRecordingModeBloc>().add(
                      LoadWalkRecordingModeEvent(),
                    );
                    context.read<TodayWalkTotalsBloc>().add(
                      LoadTodayWalkTotalsEvent(),
                    );
                  });
                },
                child: BlocBuilder<ProfilePhotoBloc, ProfilePhotoState>(
                  builder: (context, photo) => ProfileAvatar(
                    path: photo.photos.avatarPath,
                    size: avatarSize,
                    ringColor: colors.onPrimary,
                    fallback: InitialsAvatar(
                      firstName: state.name[0],
                      lastName: state.name[1],
                      size: avatarSize,
                      backgroundColor: colors.surface,
                      textColor: isDark
                          ? colors.textPrimary
                          : colors.onSecondary,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
