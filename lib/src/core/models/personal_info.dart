// UC-502: datos personales que ingresa el miembro.

// Límites solo para descartar errores de captura; los mismos que valida la API.
const int minimumAge = 5;
const int maximumAge = 120;

/// Años cumplidos a la fecha de [today].
int ageOn(DateTime dateOfBirth, DateTime today) {
  final hadBirthday =
      today.month > dateOfBirth.month ||
      (today.month == dateOfBirth.month && today.day >= dateOfBirth.day);
  return today.year - dateOfBirth.year - (hadBirthday ? 0 : 1);
}

class PersonalInfo {
  /// 'male' o 'female'; null si aún no se ingresa.
  final String? gender;

  /// Solo importa el día (sin hora).
  final DateTime? dateOfBirth;

  const PersonalInfo({this.gender, this.dateOfBirth});

  /// true si [next] cambia un dato que ya estaba guardado. Completar uno que
  /// faltaba no cuenta como cambio.
  bool isChangedBy(PersonalInfo next) =>
      (gender != null && next.gender != gender) ||
      (dateOfBirth != null && next.dateOfBirth != dateOfBirth);
}
