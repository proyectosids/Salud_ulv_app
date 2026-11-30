import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/core/usecase/profile/select_role_usecase.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/user_repo.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_bloc/profile_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_bloc/profile_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/profile_bloc/profile_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/auth/splash_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
// CAMBIO (rediseño de avisos): los avisos de esta pantalla usan CustomSnackBar.
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';


class SelectRolePage extends StatelessWidget {
  const SelectRolePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SelectRoleBloc(
        selectRoleUseCase: SelectRoleUseCase(CurrentUserSession(), UserLocalRepo())),
      
      child: _SelectRolePage()
    );
  }
}


class _SelectRolePage extends StatefulWidget {
  const _SelectRolePage();

  @override
  State<_SelectRolePage> createState() => _SelectRolePageState();
}



class _SelectRolePageState extends State<_SelectRolePage> {

  // @override
  // void initState() {
  //   super.initState();
  //   context.read<GetProfileInfoBloc>().add(GetProfileEvent());
  //   context.read<CanChangeRoleBloc>().add(CanChangeRoleEvent());
  // }


  @override
  Widget build(BuildContext context) {
    
    return Scaffold(
      backgroundColor: context.colors.background,

      body: SafeArea(
        top: true,
        bottom: true,

        child: BlocListener<SelectRoleBloc, ProfileState>(
          listener: (context, state) {
            if (state is RoleSelected) {
              CustomSnackBar.showSuccess(
                context,
                'Rol cambiado a: ${state.role}',
              );

              Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const SplashPage(),
                  ),
                  (route) => false,
              );
        
              // if(state.role == 'Member'){
              //   Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => MemberHomePage()));
              // } else if(state.role == 'Admin'){
              //   Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => AdminHomePage()));
              // }
        
        
            }
          },
        
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: .center,
                children: [

                  CustomTextWidget(label: 'Selecciona un rol', fontSize: context.fontsSize.display, fontWeight: .w700,),
                  SizedBox(height: context.spacing.lg,),
                    
                  // ElevatedButton(
                  //   onPressed: () {
                  //     context.read<SelectRoleBloc>().add(SelectRoleEvent('Member'));
                  //   },
                  //   child: const Text('Miembro'),
                  // ),
                    
                  // const SizedBox(height: 10),
                  // ElevatedButton(
                  //   onPressed: () {
                  //     context.read<SelectRoleBloc>().add(SelectRoleEvent('Admin'));
                  //   },
                    
                  //   child: const Text('Administrador'),
                  // ),
            
                  GridActionTile(
                    icon: FontAwesomeIcons.solidUser,                 
                    labelPrefix: 'Miembro',
                    label: 'Realiza actividades físicas, registra datos antropométricos, lleva un seguimiento y observa tu progreso', 
                    titleFontWeight: FontWeight.w700,
                    
                    onTap: () {context.read<SelectRoleBloc>().add(SelectRoleEvent('Member'));}
                  ),
            
                  const SizedBox(height: 20),
            
                  GridActionTile(
                    icon: FontAwesomeIcons.userShield, 
                    labelPrefix: 'Administrador',
                    label: 'Consulta datos de actividades físicas y antropometría de los miembros mediante gráficas y estadísticas', 
                    onTap: () {context.read<SelectRoleBloc>().add(SelectRoleEvent('Admin'));}
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

}