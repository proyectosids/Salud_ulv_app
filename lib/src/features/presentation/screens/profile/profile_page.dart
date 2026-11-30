// CAMBIOS (rediseño del perfil):
// - Tarjeta nueva con foto de perfil y de fondo (ProfileHeaderCard), guardadas
//   solo en el teléfono (ProfilePhotoBloc).
// - Todas las opciones usan SettingsGroup / SettingsTile; las que tienen varias
//   alternativas abren un diálogo (el tema era un menú emergente).
// - "Cuenta" se divide en "Mi cuenta" y "Sesión"; "Personales" pasa a llamarse
//   "Datos personales"; fila nueva "Acerca de".
// - ARREGLO: "Eliminar cuenta" no tenía botones y no borraba la cuenta.
//
// CAMBIOS (UC-502): "Personales" abre un formulario con sexo y fecha de
// nacimiento que se guarda en el servidor (antes solo el sexo, solo local, con
// SetGenderBloc); el perfil muestra la fecha de nacimiento.
//
// CAMBIOS (recordatorio de ejercicio): nueva sección "Recordatorios" debajo de
// Ejercicios (solo cuentas de Miembro). Al cerrar sesión o borrar la cuenta se
// apaga.
//
// CAMBIOS (ver bienvenida otra vez): en "Información" hay una fila "Ver
// bienvenida" (solo cuentas de Miembro, las únicas que la ven al registrarse)
// que vuelve a mostrar el onboarding. Ver [_ReplayOnboardingTile].
import 'dart:async'; // recordatorio de ejercicio (unawaited)

import 'package:flutter/material.dart';
// Recordatorio de ejercicio: sección "Recordatorios".
import 'package:salud_ulv_app/src/features/presentation/bloc/motivation_reminder_bloc/motivation_reminder_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/motivation_reminder_bloc/motivation_reminder_event.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/motivation_reminder_section.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/services/motivation_reminder_factory.dart';
import 'package:salud_ulv_app/src/core/data/source/local/preferences/onboarding_store.dart'; // ONBOARDING
import 'package:salud_ulv_app/src/core/usecase/onboarding/onboarding_usecase.dart'; // ONBOARDING
import 'package:salud_ulv_app/src/features/presentation/screens/onboarding/onboarding_overlay.dart'; // ONBOARDING
import 'package:salud_ulv_app/src/core/data/source/network/personal_info_controller.dart';
import 'package:salud_ulv_app/src/core/usecase/profile/personal_info_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/personal_info_bloc/personal_info_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/personal_info_bloc/personal_info_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/personal_info_bloc/personal_info_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/personal_info_form.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/data/source/network/auth_controller.dart';
import 'package:salud_ulv_app/src/core/data/source/token/token.dart';
import 'package:salud_ulv_app/src/core/models/admin.dart';
import 'package:salud_ulv_app/src/core/models/member.dart';
import 'package:salud_ulv_app/src/core/models/user.dart';
import 'package:salud_ulv_app/src/core/usecase/auth/delete_acc_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/auth/logout_usecase.dart';
import 'package:salud_ulv_app/src/core/usecase/profile/can_change_roles_verifier.dart';
// import 'package:salud_ulv_app/src/core/models/user.dart';
import 'package:salud_ulv_app/src/core/usecase/profile/get_profile_info_usecase.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/data/source/token/token_storage.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/member_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/user_repo.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/auth_bloc/auth_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/auth_bloc/auth_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/auth_bloc/auth_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_bloc/profile_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_bloc/profile_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_bloc/profile_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/auth/splash_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/select_role_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/launch_url.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/popups.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
// UC-202 · Fase 2: sección "Ejercicios" (registro de caminatas manual / automático)
import 'package:salud_ulv_app/src/core/data/source/local/preferences/exercise_preferences_store.dart';
import 'package:salud_ulv_app/src/core/models/walk_recording_mode.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/walk_recording_mode_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_event.dart';
// UC-208: "Ejercicios" junta el registro de caminatas (UC-202) y las metas.
// Reemplaza el uso directo de WalkRecordingModeSection por ExerciseSettingsSection.
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_event.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/exercise_settings_section.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/map_preference_section.dart';
// CAMBIO (paletas de color): fila "Paleta de colores" en Apariencia.
import 'package:salud_ulv_app/src/features/presentation/screens/profile/palette_section.dart';
// CAMBIO (rediseño del perfil).
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/settings_tiles.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/about_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/profile/profile_header_card.dart';
import 'package:salud_ulv_app/src/core/data/source/local/files/profile_photo_store.dart';
import 'package:salud_ulv_app/src/core/models/profile_photo.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_photo_bloc/profile_photo_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_photo_bloc/profile_photo_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_photo_bloc/profile_photo_state.dart';
import 'package:salud_ulv_app/src/features/services/auto_recording_permission_service.dart';
import 'package:salud_ulv_app/src/features/services/exercise_permission_service.dart';

class ProfileMainPage extends StatelessWidget {
  const ProfileMainPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => GetProfileInfoBloc(
            getUserInfoUsecase: GetProfileInfoUsecase(
              UserLocalRepo(),
              CurrentUserSession(),
              MemberLocalRepo(),
            ),
          ),
        ),

        BlocProvider(
          create: (context) =>
              LogoutBloc(logoutUseCase: LogoutUsecase(TokenStorage())),
        ),

        BlocProvider(
          create: (context) => CanChangeRoleBloc(
            canChangeRolesVerifier: CanChangeRolesVerifier(
              CurrentUserSession(),
              UserLocalRepo(),
            ),
          ),
        ),

        BlocProvider(
          create: (context) => DeleteAccBloc(
            deleteAccUseCase: DeleteAccUsecase(
              AuthHTTPController(),
              UserLocalRepo(),
              TokenHandler(),
              TokenStorage(),
              photoRepo: const ProfilePhotoStore(),
            ),
          ),
        ),

        BlocProvider(
          create: (context) => PersonalInfoBloc(
            loadUseCase: LoadPersonalInfoUseCase(
              MemberLocalRepo(),
              PersonalInfoController(),
              CurrentUserSession(),
            ),
            saveUseCase: SavePersonalInfoUseCase(
              MemberLocalRepo(),
              PersonalInfoController(),
              CurrentUserSession(),
            ),
          )..add(LoadPersonalInfoEvent()),
        ),

        // Recordatorio de ejercicio: solo se crea si la sección se muestra.
        BlocProvider(
          create: (context) => MotivationReminderBloc(
            useCase: createMotivationReminderUseCase(),
          )..add(const LoadMotivationReminderEvent()),
        ),

        // UC-202 · Fase 2: modo de registro de las caminatas (Ejercicios).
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
      ],

      child: _ProfileMainPage(),
    );
  }
}

class _ProfileMainPage extends StatefulWidget {
  const _ProfileMainPage();

  @override
  State<_ProfileMainPage> createState() => _ProfileMainPageState();
}

class _ProfileMainPageState extends State<_ProfileMainPage> {
  String? email;

  @override
  void initState() {
    super.initState();
    context.read<GetProfileInfoBloc>().add(GetProfileEvent());
    context.read<CanChangeRoleBloc>().add(CanChangeRoleEvent());
    // UC-208: muestra las metas de la cuenta actual.
    context.read<ExerciseGoalsBloc>().add(const LoadExerciseGoalsEvent());
    // Fotos de la cuenta actual (el bloc es de toda la app).
    context.read<ProfilePhotoBloc>().add(const LoadProfilePhotosEvent());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,

      appBar: AppBar(
        backgroundColor: context.colors.background,
        // toolbarHeight: 80,
        elevation: 0,
        // leading: IconButton(
        //   icon: Icon(Icons.arrow_back_ios_new, color: context.colors.primary),
        //   onPressed: () => Navigator.pop(context),
        // ),
        title: CustomTextWidget(label: "Perfil", fontSize: context.fontsSize.headline, fontWeight: .w700,),
        centerTitle: true,
      ),

      body: SafeArea(
        top: true,
        bottom: true,

        child: MultiBlocListener(
          listeners: [
            BlocListener<GetProfileInfoBloc, ProfileState>(
              listener: (context, state) {
                if (state is ProfileError) {
                  // CAMBIO (rediseño de avisos): usa CustomSnackBar.
                  CustomSnackBar.showError(context, state.message);
                }
              },
            ),

            BlocListener<LogoutBloc, AuthState>(
              listener: (context, state) {
                if (state is Unauthenticated) {
                  _turnOffAutomaticWalkRecording(context); // UC-202 · Fase 2
                  // Sin sesión no debe quedar a la vista la foto de nadie.
                  context.read<ProfilePhotoBloc>().add(
                    const ClearProfilePhotosEvent(),
                  );
                  unawaited(createMotivationReminderUseCase().turnOff());
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => SplashPage()),
                  );
                }
                if (state is AuthError) {
                  // CAMBIO (rediseño de avisos): usa CustomSnackBar.
                  CustomSnackBar.showError(context, state.message);
                }
              },
            ),

            BlocListener<DeleteAccBloc, AuthState>(
              listener: (context, state) {
                if (state is Unauthenticated) {
                  _turnOffAutomaticWalkRecording(context); // UC-202 · Fase 2
                  // Sin sesión no debe quedar a la vista la foto de nadie.
                  context.read<ProfilePhotoBloc>().add(
                    const ClearProfilePhotosEvent(),
                  );
                  unawaited(createMotivationReminderUseCase().turnOff());
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => SplashPage()),
                  );
                }
                if (state is AuthError) {
                  CustomSnackBar.showError(context, state.message);
                }
              },
            ),

            BlocListener<PersonalInfoBloc, PersonalInfoState>(
              listener: (context, state) {
                if (state is PersonalInfoSaved) {
                  CustomSnackBar.showSuccess(
                    context,
                    "Datos guardados exitosamente",
                  );
                }
                if (state is PersonalInfoSaveFailed) {
                  CustomSnackBar.showError(context, state.message);
                }
                // Vuelve a leer el perfil con los datos recién guardados.
                if (state is PersonalInfoReady || state is PersonalInfoSaved) {
                  context.read<GetProfileInfoBloc>().add(GetProfileEvent());
                }
              },
            ),

            BlocListener<ProfilePhotoBloc, ProfilePhotoState>(
              listener: (context, state) {
                if (state is ProfilePhotoFailed) {
                  CustomSnackBar.showError(context, state.message);
                }
              },
            ),

            // BlocListener<CanChangeRoleBloc, ProfileState>(
            //   listener: (context, state) {
            //     if (state is CanChangeRole) {
            //       ScaffoldMessenger.of(context).showSnackBar(
            //         SnackBar(content: Text('Rol seleccionado: ${state.canChange}')),
            //       );
            //     }
            //   }),
          ],

          child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.all(context.spacing.md),
              child: Column(
                crossAxisAlignment: .stretch,
                children: [
                  BlocBuilder<GetProfileInfoBloc, ProfileState>(
                    // Al releer el perfil no se borra la tarjeta.
                    buildWhen: (_, state) => state is! ProfileLoading,
                    builder: (context, state) {
                      if (state is ProfileLoaded) {
                        debugPrint(
                          'IU profile user type: ${(state.user is User)}',
                        );
                        if (state.user is Member) {
                          final member = state.user as Member;
                          email = member.email;
                          debugPrint('In the UI profile: $member');

                          return BlocBuilder<
                            ProfilePhotoBloc,
                            ProfilePhotoState
                          >(
                            builder: (context, photo) => ProfileHeaderCard(
                              member: member,
                              photos: photo.photos,
                              saving: photo is ProfilePhotoSaving
                                  ? photo.kind
                                  : null,
                              onEditPhoto: (kind) =>
                                  _editPhoto(context, kind),
                            ),
                          );
                        } else if (state.user is Admin) {
                          final user = state.user as User;
                          email = user.email;

                          return Column(
                            mainAxisAlignment: .center,
                            children: [
                              TextTile(label: user.userCode!),
                              Text('ID: ${user.userUUID} '),
                              Text('Matricula: ${user.userCode} '),
                              Text(
                                '${user.firstname} ${user.surname} ${user.lastname}',
                              ),
                              Text('Correo: ${user.email} '),
                              Text('Perfil: ${user.currentRole} '),
                            ],
                          );
                        }
                      }

                      return const SizedBox();
                    },
                  ),
                  SizedBox(height: context.spacing.lg),

                  const _AccountSettings(),
                  SizedBox(height: context.spacing.lg),

                  const SettingsGroup(
                    title: 'Apariencia',
                    children: [
                      _ThemeModeSelector(),
                      // CAMBIO (paletas de color): elegir los colores.
                      PaletteSelector(),
                    ],
                  ),
                  SizedBox(height: context.spacing.lg),

                  // UC-202 · Fase 2 + UC-208: Ejercicios (registro de
                  // caminatas y metas), juntos en un solo apartado.
                  const ExerciseSettingsSection(),
                  SizedBox(height: context.spacing.lg),

                  // Recordatorio de ejercicio (solo Miembro).
                  const _MemberReminderSettings(),

                  // Mapa predeterminado: el que se abre siempre en
                  // Actividades y al ver una ruta (shared_preferences).
                  const MapPreferenceSection(),
                  SizedBox(height: context.spacing.lg),

                  const _InformationSettings(),
                  SizedBox(height: context.spacing.lg),

                  SettingsGroup(
                    title: 'Sesión',
                    children: [
                      SettingsTile(
                        icon: Icons.logout_rounded,
                        title: 'Cerrar sesión',
                        onTap: () => _confirmLogout(context),
                      ),
                      SettingsTile(
                        icon: Icons.delete_outline_rounded,
                        title: 'Eliminar cuenta',
                        danger: true,
                        onTap: () => _confirmDeleteAccount(context),
                      ),
                    ],
                  ),
                  SizedBox(height: context.spacing.md),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Elegir de la galería o quitar la foto.
  Future<void> _editPhoto(BuildContext context, ProfilePhotoKind kind) async {
    final bloc = context.read<ProfilePhotoBloc>();
    final hasPhoto = bloc.state.photos.pathOf(kind) != null;

    final action = await showOptionsDialog<_PhotoAction>(
      context,
      title: kind == ProfilePhotoKind.avatar
          ? 'Foto de perfil'
          : 'Foto de fondo',
      footnote: 'Se guarda solo en este teléfono.',
      options: [
        const SettingsOption(
          value: _PhotoAction.pick,
          label: 'Elegir de la galería',
          icon: Icons.photo_library_rounded,
        ),
        if (hasPhoto)
          const SettingsOption(
            value: _PhotoAction.remove,
            label: 'Quitar foto',
            icon: Icons.delete_outline_rounded,
            danger: true,
          ),
      ],
    );

    switch (action) {
      case _PhotoAction.pick:
        bloc.add(ChangeProfilePhotoEvent(kind));
      case _PhotoAction.remove:
        bloc.add(RemoveProfilePhotoEvent(kind));
      case null:
        break;
    }
  }

  void _confirmLogout(BuildContext context) {
    final bloc = context.read<LogoutBloc>();

    CustomDialog.show(
      context,
      title: 'Cerrar sesión',
      icon: Icons.logout_rounded,
      showActions: true,
      okLabel: 'Cerrar sesión',
      onOkPressed: () => bloc.add(LogoutEvent()),
      child: const CustomTextWidget(
        label: '¿Quieres cerrar sesión?',
        textAlign: TextAlign.center,
        maxLines: null,
      ),
    );
  }

  void _confirmDeleteAccount(BuildContext context) {
    final bloc = context.read<DeleteAccBloc>();
    final account = email == null ? 'tu cuenta' : 'la cuenta $email';

    CustomDialog.show(
      context,
      title: 'Eliminar cuenta',
      icon: Icons.warning_amber_rounded,
      iconColor: context.colors.danger,
      showActions: true,
      okLabel: 'Eliminar',
      okColor: context.colors.danger,
      onOkPressed: () => bloc.add(DeleteAccountEvent()),
      child: CustomTextWidget(
        label:
            'Se perderán todos los datos y el progreso de $account. Esta '
            'acción no se puede deshacer.',
        textAlign: TextAlign.center,
        maxLines: null,
      ),
    );
  }
}

enum _PhotoAction { pick, remove }

// Datos personales y, si la cuenta tiene más de un rol, cambiar de cuenta.
class _AccountSettings extends StatelessWidget {
  const _AccountSettings();

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<GetProfileInfoBloc>().state;
    final canChange = context.watch<CanChangeRoleBloc>().state is CanChangeRole;
    final isAdmin = profile is ProfileLoaded && profile.user is Admin;

    return SettingsGroup(
      title: 'Mi cuenta',
      children: [
        SettingsTile(
          icon: Icons.person_rounded,
          title: 'Datos personales',
          subtitle: 'Sexo y fecha de nacimiento',
          // UC-502: sexo y fecha de nacimiento.
          onTap: () => showPersonalInfoDialog(context),
        ),
        if (canChange)
          SettingsTile(
            icon: Icons.verified_user_rounded,
            title: 'Cambiar cuenta',
            subtitle: isAdmin ? 'Administrador' : 'Miembro',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const SelectRolePage()),
            ),
          ),
      ],
    );
  }
}

// Acerca de, ver la bienvenida otra vez (solo Miembro) y privacidad.
class _InformationSettings extends StatelessWidget {
  const _InformationSettings();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<GetProfileInfoBloc, ProfileState>(
      // Al releer el perfil la fila no desaparece.
      buildWhen: (_, state) => state is! ProfileLoading,
      builder: (context, state) {
        final isMember = state is ProfileLoaded && state.user is Member;

        return SettingsGroup(
          title: 'Información',
          children: [
            SettingsTile(
              icon: Icons.info_outline_rounded,
              title: 'Acerca de',
              subtitle: 'La universidad y la aplicación',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AboutPage()),
              ),
            ),
            // CAMBIO (ver bienvenida otra vez): repite el onboarding (solo
            // cuentas de Miembro, igual que en MainWrapper).
            if (isMember)
              SettingsTile(
                icon: Icons.slideshow_rounded,
                title: 'Ver bienvenida',
                onTap: () => showOnboardingReplay(
                  context,
                  useCase: OnboardingUseCase(
                    const OnboardingStore(),
                    CurrentUserSession(),
                    UserLocalRepo(),
                  ),
                ),
              ),
            SettingsTile(
              icon: Icons.privacy_tip_rounded,
              title: 'Política de Privacidad',
              trailingIcon: Icons.open_in_new_rounded,
              onTap: () => launchUrls(
                'https://ajrn-8bit.github.io/privacy_policies/salud-ulv/index.html',
              ),
            ),
          ],
        );
      },
    );
  }
}

// UC-202 · Fase 2: al cerrar sesión o borrar la cuenta se apaga el registro
// automático de caminatas. Sin una cuenta no hay dónde guardar las actividades,
// y el servicio seguiría con su notificación fija y escuchando el movimiento de
// un dispositivo sin sesión. Al volver a entrar, se activa de nuevo desde aquí.
void _turnOffAutomaticWalkRecording(BuildContext context) {
  context.read<WalkRecordingModeBloc>().add(
    ChangeWalkRecordingModeEvent(WalkRecordingMode.manual, silent: true),
  );
}

// Recordatorio de ejercicio: la pestaña Actividades solo existe para Miembro,
// así que la sección también.
class _MemberReminderSettings extends StatelessWidget {
  const _MemberReminderSettings();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<GetProfileInfoBloc, ProfileState>(
      // Al releer el perfil la sección no desaparece.
      buildWhen: (_, state) => state is! ProfileLoading,
      builder: (context, state) {
        if (state is! ProfileLoaded || state.user is! Member) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: EdgeInsets.only(bottom: context.spacing.lg),
          child: const MotivationReminderSection(),
        );
      },
    );
  }
}

class _ThemeModeSelector extends StatelessWidget {
  const _ThemeModeSelector();

  static IconData _icon(ThemeMode mode) => switch (mode) {
    ThemeMode.system => Icons.brightness_auto_rounded,
    ThemeMode.light => Icons.light_mode_rounded,
    ThemeMode.dark => Icons.dark_mode_rounded,
  };

  static String _label(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'Usar configuración del dispositivo',
    ThemeMode.light => 'Modo claro',
    ThemeMode.dark => 'Modo oscuro',
  };

  @override
  Widget build(BuildContext context) {
    final controller = ThemeControllerScope.of(context);

    return SettingsTile(
      icon: _icon(controller.mode),
      title: 'Tema de la aplicación',
      subtitle: _label(controller.mode),
      onTap: () => _chooseMode(context, controller),
    );
  }

  Future<void> _chooseMode(
    BuildContext context,
    ThemeController controller,
  ) async {
    final selected = await showOptionsDialog<ThemeMode>(
      context,
      title: 'Tema de la aplicación',
      selected: controller.mode,
      options: [
        for (final mode in [ThemeMode.system, ThemeMode.light, ThemeMode.dark])
          SettingsOption(
            value: mode,
            label: switch (mode) {
              ThemeMode.system => 'Sistema',
              ThemeMode.light => 'Claro',
              ThemeMode.dark => 'Oscuro',
            },
            icon: _icon(mode),
          ),
      ],
    );
    if (selected != null) await controller.setMode(selected);
  }
}
