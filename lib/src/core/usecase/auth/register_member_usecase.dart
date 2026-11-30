import 'package:flutter/foundation.dart'; // ONBOARDING (debugPrint)
import 'package:salud_ulv_app/src/core/models/roles.dart';
import 'package:salud_ulv_app/src/core/models/user.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/onboarding_repo.dart'; // ONBOARDING
import 'package:salud_ulv_app/src/core/usecase/onboarding/onboarding_usecase.dart'; // ONBOARDING
import 'package:salud_ulv_app/src/core/repositories/repos/auth_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/check_connection_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/auth_usecase.dart';
import 'package:uuid/uuid.dart';

class RegisterUserUsecase implements IRegisterMemberUseCase {
  final IAuthExtRepo authExtRepo;
  final IUserLocalRepo userLocalRepo;
  final ICheckConnectionRepo checkConnectionRepo;
  final ITokenStorageRepo tokenStorageRepo;
  final ITokenRepo tokenRepo;

  // ONBOARDING (parámetro agregado): opcional para no romper a quien ya
  // construye este caso de uso sin él.
  final IOnboardingRepo? onboarding;

  const RegisterUserUsecase(
    this.authExtRepo,
    this.userLocalRepo,
    this.checkConnectionRepo,
    this.tokenStorageRepo,
    this.tokenRepo, {
    this.onboarding,
  });

  String capitalize(String text) {
  if (text.isEmpty) return text;

  return text[0].toUpperCase() + text.substring(1).toLowerCase();
}



  @override
  Future<void> execute(User user, String password, int typeID) async {
    // Antes, sin conexión según connectivity_plus, salía en silencio y el BLoC
    // daba por buena la cuenta (Authenticated) sin haberla creado.
    await checkConnectionRepo.hasConnection();

    // sets users last fields
    // user.userUUID = "B6E2C4F8-9A3D-4E1C-8F6B-3D7A2E9C5F14";
    user.userUUID = Uuid().v4().toUpperCase();
    user.currentRole = RoleStrings.member;
    user.roles = [RoleStrings.member];
    user.createdAt = DateTime.now().toUtc();

    // Capitalizes the user names
    user.firstname = capitalize(user.firstname!);
    user.surname = capitalize(user.surname!);
    user.lastname = capitalize(user.lastname!);

    

    final verificationToken = await tokenStorageRepo.getOTPToken();
    if (verificationToken == null) {
      throw Exception('Debes verificar tu correo antes de registrarte');
    }

    // registers user in the API
    final registered = await authExtRepo.registerMember(
      user,
      password,
      typeID,
      verificationToken,
    );
    if (!registered) throw Exception('Error al registrar usuario');

    // ONBOARDING: la cuenta ya existe; se deja pendiente su bienvenida. Si no
    // se puede guardar, el registro sigue siendo válido.
    final email = user.email;
    if (onboarding != null && email != null) {
      try {
        await onboarding!.savePendingAccount(normalizeOnboardingEmail(email));
      } catch (error) {
        debugPrint('No se pudo dejar pendiente la bienvenida: $error');
      }
    }

    return;
  }
}
