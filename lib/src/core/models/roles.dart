

class RoleStrings {
  static const admin = "Admin";
  static const member = "Member";
  static const guest = "Guest";
}


enum UserRole { admin, member, guest }

extension UserRoleParsing on String? {
  UserRole? toUserRole() => switch (this) {
    // UC-003: modo administrador desactivado en la app (se usa el panel web).
    // Una sesión guardada como "Admin" se abre como miembro. Para reactivarlo,
    // quita esta línea y descomenta la original.
    // RoleStrings.admin => UserRole.admin,
    RoleStrings.admin => UserRole.member,
    RoleStrings.member => UserRole.member,
    RoleStrings.guest => UserRole.guest,
    _ => null, // unknown/unexpected role from backend
  };
}