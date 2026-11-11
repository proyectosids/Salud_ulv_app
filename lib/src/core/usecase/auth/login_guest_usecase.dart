import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/models/member.dart';
import 'package:salud_ulv_app/src/core/models/roles.dart';
import 'package:salud_ulv_app/src/core/models/user.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/auth_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/check_connection_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/auth_usecase.dart';
import 'package:uuid/uuid.dart';

class LoginGuestUsecase implements ILoginGuestUseCase {
  // final IAuthExtRepo authRepo;
  final ITokenRepo tokenRepo;
  final ITokenStorageRepo tokenStorageRepo;
  // final ICheckConnectionRepo checkConnectionRepo;
  final IUserLocalRepo userRepo;
  final IMemberLocalRepo memberLocalRepo;

  const LoginGuestUsecase(
    // this.authRepo,
    this.tokenRepo,
    this.tokenStorageRepo,
    // this.checkConnectionRepo,
    this.userRepo,
    this.memberLocalRepo,
  );

  // Prueba cerrada: firma local, sin seguridad real.
  static const _secret = 'clave-local-prueba-cerrada';
  static const _guestLifetime = Duration(days: 5);

  @override
  Future<void> execute() async {
    // 1. Si ya hay un token de invitado vigente, no crees otro invitado.
    final saved = await tokenStorageRepo.getUserToken();
    if (saved != null && !tokenRepo.isExpired(saved)) {
      final data = tokenRepo.decode(saved);
      if (data['role'] == RoleStrings.guest && data['uuid'] != null) {
        debugPrint('Guest token still valid, reusing');
        return;
      }
    }

    // 2. Identidad nueva
    final userUUID = const Uuid().v4().toUpperCase();
    final userCode = 'G-${userUUID.substring(0, 8)}';
    final roles = [RoleStrings.guest];

    
    // api jwt format
// const token = await this.tokenService.generate({
//             user: user,
//             roles: roles,
//             groupID: groupID,
//             typeID: type,
//         });
    final user = User(
      userUUID: userUUID,
      userCode: userCode,
      firstname: 'Invitado',
      surname: '',
      lastname: '',
      email: '',
      currentRole: roles.first,
      roles: roles,
      createdAt: DateTime.now().toUtc(),
    );

    // 3. Generar y guardar el JWT (mismos claims que lee tu TokenHandler)
    final token = JWT({
  'user': {
    'userUUID': user.userUUID,
    'userCode': user.userCode,
    'firstname': user.firstname,
    'surname': user.surname,
    'lastname': user.lastname,
    'email': user.email,
    'currentRole': user.currentRole,
    'createdAt': user.createdAt!.toIso8601String(),
  },
  'roles': roles,
  'groupID': 0,
  'typeID': 0,
}).sign(SecretKey(_secret), expiresIn: _guestLifetime);

    await tokenStorageRepo.saveUserToken(token);

    // 4. Crear usuario local con los datos del token
    // final roles = [RoleStrings.guest];


    await userRepo.save(user);

    final memberInfo = MemberInfo(
      userUUID: user.userUUID,
      groupID: 0,
      typeID: 0,
    );

    await memberLocalRepo.saveInfo(memberInfo);
  }
}