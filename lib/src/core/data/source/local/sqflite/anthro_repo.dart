import 'package:flutter/widgets.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/data/DTOs/anthro_dto.dart';
// import 'package:salud_ulv_app/src/features/data/source/local/services/current_user_service.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/db_config.dart';
import 'package:sqflite/sqflite.dart';




class AnthroLocalStorage implements IAnthropometricLocalRepo{
  Future<Database> get _db async => await AppDatabase.database;
  // final CurrentUserSession currentUserSession = CurrentUserSession();

  @override
  Future<void> saveBasics(Anthropometrics data) async {
    try {

      final db = await _db;
      final model = AnthropometricsDTO.fromDomain(data);

      await db.insert('Anthropometrics', model.toMap());
      
    } catch (e) {
      debugPrint(e.toString());
      throw Exception("Error in saving data $e");
    }
  }



  
  // UC-005 ─────────────────────────────────────────────────
  // Condición que define "registro actualizable" (regla: solo UNA vez):
  //  - isModified = 0          → nunca se ha actualizado
  //  - columnas avanzadas NULL → protege registros creados con el flujo
  //                              antiguo que ya traen datos avanzados.
  static const _updatableWhere =
      'anthropometricID = ? AND userUUID = ? AND isModified = 0 '
      'AND COALESCE(smm, 0) = 0 AND COALESCE(fatMass, 0) = 0 '
      'AND COALESCE(bodyFatPercentage, 0) = 0 AND COALESCE(whr, 0) = 0';

  @override
  Future<Anthropometrics?> getById(String userUUID, String anthropometricID) async {
    try {
      final db = await _db;
      final rows = await db.query(
        'Anthropometrics',
        where: 'anthropometricID = ? AND userUUID = ?',
        whereArgs: [anthropometricID, userUUID],
        limit: 1,
      );

      if (rows.isEmpty) return null;
      return AnthropometricsDTO.fromMap(rows.first).toDomain();

    } catch (e) {
      throw Exception("Error while getting data $e");
    }
  }

  @override
  Future<bool> isUpdatable(String userUUID, String anthropometricID) async {
    try {
      final db = await _db;
      final rows = await db.query(
        'Anthropometrics',
        columns: ['anthropometricID'],
        where: _updatableWhere,
        whereArgs: [anthropometricID, userUUID],
        limit: 1,
      );
      final canUpdate = rows.isNotEmpty;
      debugPrint(canUpdate.toString());
      return canUpdate;

    } catch (e) {
      return false; // ante la duda, no se ofrece la opción de actualizar
    }
  }

  // UC-005: actualiza el registro existente (ya no inserta uno nuevo).
  @override
  Future<void> updateAdvanced(String userUUID, String anthropometricID, Anthropometrics data) async {
    try {
      final db = await _db;

      debugPrint('In Anthro Repo -------');
      debugPrint(anthropometricID);
      debugPrint(data.smm.toString());
      debugPrint(data.fatMass.toString());
      debugPrint(data.bodyFatPercentage.toString());
      debugPrint(data.whr.toString());

      // UPDATE condicionado y atómico: aunque se dispare dos veces (doble tap)
      // solo la primera encuentra el registro con isModified = 0.
      final updated = await db.update(
        'Anthropometrics',
        {
          'smm': data.smm,
          'fatMass': data.fatMass,
          'bodyFatPercentage': data.bodyFatPercentage,
          'whr': data.whr,
          'isModified': 1,
          // Queda pendiente de sincronizar para que el cambio llegue a la API.
          'isSynced': 0,
        },
        where: _updatableWhere,
        whereArgs: [anthropometricID, userUUID],
      );

      if (updated == 0) throw Exception('No rows updated');

    } catch (e) {
      throw Exception("Error in updating data $e");
    }
  }




  @override
  Future<List<Anthropometrics>?> getAll(String userUUID) async{
    try {
      final db = await _db;

      final data = await db.query(
        'Anthropometrics', 
        where: 'userUUID = ?',
        whereArgs: [userUUID],
        orderBy: 'registeredAt DESC');

      if(data.isEmpty) return null;

      final result = data.map((row) => AnthropometricsDTO.fromMap(row).toDomain()).toList();
      debugPrint(data.toString());
      return result;
      
    } catch (e) {
      throw Exception("Error while getting data $e");
    }
  }

  
  @override
  Future<Anthropometrics?> getRecent(String userUUID) async{
    try {
      final db = await _db;

      final data = await db.query('Anthropometrics', 
        where: 'userUUID = ?',
        whereArgs: [userUUID],
        orderBy: 'registeredAt DESC',
        limit: 1);

      if(data.isEmpty) return null;
      

      final result = AnthropometricsDTO.fromMap(data.first).toDomain();
      return result;
      
    } catch (e) {
      throw Exception("Error while getting data");
    }
  }


  @override
  Future<List<Map<String,dynamic>>?> getByField(String userUUID, String field) async{
    try {
      final db = await _db;

      final data = await db.query('Anthropometrics', 
        columns: ['registeredAt', field,], 
        where: '$field IS NOT NULL AND userUUID = ?',
        whereArgs: [userUUID],
        orderBy: 'registeredAt DESC'
        ); 

      if(data.isEmpty) return null;

      final result = data.map((row) => {
        'value': (row[field] as num).toDouble(),
        'date': DateTime.parse(row['registeredAt'] as String).toLocal(),
      }).toList();
      
      return result;
      
    } catch (e) {
      throw Exception("Error while getting data");
    }
  }


  @override
  Future<void> markAsSynced(String anthropometricID) async {
    try {
      final db = await _db;

      await db.update(
        'Anthropometrics', 
        {'isSynced': 1},
        where: 'anthropometricID = ?',
        whereArgs: [anthropometricID]
      );
      
    } catch (e) {
      return;
    }
  }


  @override
  Future<List<Anthropometrics>?> getUnsynced(String userUUID) async {
    try {
      final db = await _db;

      final data = await db.query(
        'Anthropometrics',
        where: 'userUUID = ? AND isSynced = ?',
        whereArgs: [userUUID, 0],
        orderBy: 'registeredAt DESC'
      );

      final result = data.map((row) => AnthropometricsDTO.fromMap(row).toDomain()).toList();
      return result;

    } catch (e) {
      return [];
    }
  }
}
