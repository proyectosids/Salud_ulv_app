import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
// import 'package:salud_ulv_app/src/core/models/anthropometrics_advanced_ranges.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/anthropometric_usecase.dart';
import 'package:uuid/uuid.dart';

class SaveAnthroUsecase implements ISaveAnthroUseCase{
  final IAnthropometricLocalRepo anthropometricRepo;
  final ICurrentUserSession currentUserSession;

  const SaveAnthroUsecase(this.anthropometricRepo, this.currentUserSession);

  @override
  Future<void> saveBasics (Anthropometrics data) async {
    // data validation

    final ranges = basicAnthroRanges;

    if(!(data.height! >= ranges['Altura']!.min && data.height! <= ranges['Altura']!.max)){throw Exception("Altura fuera de los rangos establecidos");}

    if(!(data.weight! >= ranges['Peso']!.min && data.weight! <= ranges['Peso']!.max)){throw Exception("Peso fuera de los rangos establecidos");} //stndy

    // CAMBIO (IMC): se corrigió la fórmula (la altura viene en cm y se debe
    // dividir entre 100) y ahora también se valida el rango del IMC.
    data.bmi ??= calculateBmi(weightKg: data.weight!, heightCm: data.height!);

    if(!isBmiInRange(data.bmi!)){throw Exception("IMC fuera de los rangos establecidos");}


    // Insertion of identifiers
    data.anthropometricID = Uuid().v4().toUpperCase();
    data.userID = await currentUserSession.getCurrentUserUUID();
    data.registeredAt = DateTime.now();
    

    await anthropometricRepo.saveBasics(data);
  }

  // UC-005: Ingreso de antropométricos completo ─────────────
  // `data` debe traer anthropometricID (el registro a actualizar) y los
  // 4 datos avanzados: smm, fatMass, bodyFatPercentage y whr.
  @override
  Future<void> saveAdvanced(Anthropometrics data) async {
    final id = data.anthropometricID;
    if (id == null) throw Exception("El registro no existe");

    final userUUID = await currentUserSession.getCurrentUserUUID();
    if(userUUID == null) return;

    // Precondiciones: el registro existe y tiene altura, peso e IMC
    final record = await anthropometricRepo.getById(userUUID, id);
    if (record == null) throw Exception("El registro no existe");

    if (record.height == null || record.weight == null || record.bmi == null) {
      throw Exception("El registro no tiene los datos básicos completos");
    }

    // Regla de negocio: un registro solo se actualiza una vez
    if (!await anthropometricRepo.isUpdatable(userUUID, id)) {
      throw Exception("Este registro ya fue actualizado y no puede modificarse");
    }

    // Validación de datos
    _validateAdvanced(data.smm, 'SMM', 'Masa muscular');
    _validateAdvanced(data.fatMass, 'MasaGrasa', 'Masa de grasa');
    _validateAdvanced(data.bodyFatPercentage, 'PorcentajeGrasa', 'Porcentaje de grasa');
    _validateAdvanced(data.whr, 'ICC', 'Índice cintura-cadera');

    // Si falla, el repositorio no modifica el registro
    try {
      await anthropometricRepo.updateAdvanced(userUUID, id, data);
    } catch (_) {
      throw Exception("No se pudo actualizar el registro. Inténtalo de nuevo");
    }
  }


  // UC-005: define si se presenta la opción "agregar más datos"
  // (requiere declarar este método en ISaveAnthroUseCase, ver entrega).
  @override
  Future<bool> canUpdateAdvanced(String anthropometricID) async {
    final userUUID = await currentUserSession.getCurrentUserUUID();
    if(userUUID == null) return false;

    return anthropometricRepo.isUpdatable(userUUID, anthropometricID);
  }

  void _validateAdvanced(num? value, String rangeKey, String label) {
    final range = advancedAnthroRanges[rangeKey]!;
    if (value == null) throw Exception("$label es obligatorio");
    if (value < range.min || value > range.max) {
      throw Exception("$label fuera de los rangos establecidos");
    }
  }
}