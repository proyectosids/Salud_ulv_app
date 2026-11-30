import 'package:flutter/foundation.dart';
import 'package:salud_ulv_app/src/core/data/source/network/auth_controller.dart';
import 'package:salud_ulv_app/src/core/models/member.dart';
import 'package:salud_ulv_app/src/core/models/roles.dart';
import 'package:salud_ulv_app/src/core/models/user.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/auth_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/check_connection_repo.dart';
// import 'package:salud_ulv_app/src/core/repositories/services/current_user_session.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/token_storage_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/auth_usecase.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/profile_usecase.dart';

/// Lo que la app necesita saber de la sesión, leído del token que entrega la API.
///
/// El token ya NO se da por bueno tal cual: la API puede devolver nombres
/// vacíos/nulos (cuentas importadas), roles nulos (registro a medias) o roles que
/// la app no conoce. Antes cualquiera de esos casos hacía fallar el guardado
/// local DESPUÉS de haber guardado el token, y la persona se quedaba con una
/// sesión a medias (pantalla "Could not load your account").
@visibleForTesting
class SessionFromToken {
  const SessionFromToken(this.user, this.memberInfo);

  final User user;
  final MemberInfo memberInfo;

  static SessionFromToken parse(Map<String, dynamic> data) {
    final tokenUser = data['user'];
    if (tokenUser is! Map) {
      throw const AuthRequestException(
        'La respuesta del servidor no es válida. Inténtalo nuevamente.',
      );
    }

    String? text(String key) => tokenUser[key]?.toString();

    final userUUID = text('userUUID');
    final userCode = text('userCode');
    if (userUUID == null || userUUID.isEmpty || userCode == null) {
      throw const AuthRequestException(
        'La respuesta del servidor no es válida. Inténtalo nuevamente.',
      );
    }

    // Roles: solo los que la app conoce. Primero Admin, si no Member. Una cuenta
    // sin roles (o con roles ajenos) entra como Member en lugar de quedarse fuera.
    // UC-003: modo administrador desactivado en la app; la línea de Admin quedó
    // comentada y quien es administrador entra como Member.
    final received = (data['roles'] is List)
        ? (data['roles'] as List).whereType<String>().toList()
        : <String>[];
    final roles = <String>[
      // if (received.contains(RoleStrings.admin)) RoleStrings.admin,
      if (received.contains(RoleStrings.member)) RoleStrings.member,
    ];
    if (roles.isEmpty) roles.add(RoleStrings.member);

    final user = User(
      userUUID: userUUID,
      userCode: userCode,
      // Las columnas locales son NOT NULL: nunca se manda null.
      firstname: text('firstname') ?? '',
      surname: text('surname') ?? '',
      lastname: text('lastname') ?? '',
      email: text('email') ?? '',
      currentRole: roles.first,
      roles: roles,
      createdAt:
          DateTime.tryParse(text('createdAt') ?? '') ?? DateTime.now().toUtc(),
    );

    final memberInfo = MemberInfo(
      userUUID: userUUID,
      groupID: (data['groupID'] as num?)?.toInt(),
      typeID: (data['typeID'] as num?)?.toInt(),
    );

    return SessionFromToken(user, memberInfo);
  }
}

class LoginUsecase implements ILoginUseCase {
  final IAuthExtRepo authRepo;
  final ITokenRepo tokenRepo;
  final ITokenStorageRepo tokenStorageRepo;
  final ICheckConnectionRepo checkConnectionRepo;
  final IUserLocalRepo userRepo;
  final IMemberLocalRepo memberLocalRepo;

  /// UC-502: el login reemplaza la fila local del miembro; con esto se
  /// recuperan del servidor sus datos personales.
  final ILoadPersonalInfoUseCase? personalInfo;

  const LoginUsecase(
    this.authRepo,
    this.tokenRepo,
    this.tokenStorageRepo,
    this.checkConnectionRepo,
    this.userRepo,
    this.memberLocalRepo, {
    this.personalInfo,
  });

  @override
  Future<void> execute(String input, String password) async {
    // connectivity_plus a veces dice "sin conexión" con internet funcionando
    // (VPN, red sin validar...). Antes eso bloqueaba el inicio de sesión con un
    // "No internet"; ahora solo se deja constancia y se intenta: si de verdad no
    // hay red, la petición falla con un mensaje claro.
    if (!await checkConnectionRepo.hasConnection()) {
      debugPrint('connectivity_plus reports no connection; trying anyway');
    }

    final token = await authRepo.loginWithEmailOrCode(input, password);

    if (token == null || token.isEmpty) {
      // Antes salía en silencio y la app avanzaba sin sesión.
      throw const AuthRequestException(
        'No fue posible iniciar sesión. Inténtalo nuevamente.',
      );
    }

    // 1) Se lee el token y se guarda TODO lo local...
    final session = SessionFromToken.parse(tokenRepo.decode(token));

    try {
      debugPrint('saving user locally');
      await userRepo.save(session.user);

      debugPrint('saving member info locally');
      await memberLocalRepo.saveInfo(session.memberInfo);
    } catch (error) {
      debugPrint('Local save failed: $error');
      throw const AuthRequestException(
        'No se pudo guardar tu cuenta en este teléfono. Cierra la app, ábrela e inténtalo de nuevo.',
      );
    }

    // 2) ...y solo entonces el token. Así, si algo falla arriba, no queda una
    // sesión a medias (token guardado sin usuario local).
    debugPrint('saving token');
    await tokenStorageRepo.saveUserToken(token);

    // UC-502: si falla o tarda, el inicio de sesión sigue; el perfil lo
    // vuelve a intentar.
    try {
      await personalInfo?.execute().timeout(const Duration(seconds: 5));
    } catch (error) {
      debugPrint('Personal info not loaded at login: $error');
    }
  }
}
