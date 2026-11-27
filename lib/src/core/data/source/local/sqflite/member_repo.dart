import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/core/models/member.dart';
import 'package:salud_ulv_app/src/core/data/DTOs/member_dto.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/db_config.dart';
import 'package:sqflite/sqflite.dart';
import 'package:salud_ulv_app/src/core/models/user.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/user_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/personal_info_repo.dart';
import 'package:salud_ulv_app/src/core/models/personal_info.dart';
import 'package:salud_ulv_app/src/core/data/source/network/personal_info_controller.dart'
    show isoDay;
import 'package:salud_ulv_app/src/core/data/DTOs/user_dto.dart';

// CAMBIOS (UC-502): implementa IPersonalInfoLocalRepo (género y fecha de
// nacimiento) y getUser devuelve la fecha y edad guardadas (antes la fecha de
// hoy y 0).
class MemberLocalRepo
    implements IUsersLocalRepo, IMemberLocalRepo, IPersonalInfoLocalRepo {
  Future<Database> get _db async => await AppDatabase.database;
  final CurrentUserSession currentUserSession = CurrentUserSession();

  final _tableName = 'Members';

  @override
  Future<void> saveInfo(MemberInfo memberInfo) async {
    try {
      final db = await _db;

      // debugPrint("${memberInfo.userUUID}, ${memberInfo.groupID}, ${memberInfo.typeID}, ${memberInfo.dateOfBirth}, ${memberInfo.age}, ${memberInfo.gender}");

      final model = MemberInfoDTO.fromDomain(memberInfo).toMap();
      debugPrint(model.toString());

      await db.insert('Members', model, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (e) {
      debugPrint(e.toString());
      throw Exception('Error saving member info');
    }
  }

  @override
  Future<User?> getUser(String userUUID) async {
    try {
      final db = await _db;

      final user = await db.query(
        'Users',
        where: 'userUUID = ?',
        whereArgs: [userUUID],
      );

      if (user.isEmpty) return null;

      final userResult = UserDTO.fromMap(user.first).toDomain();

      final member = await db.query(
        'Members',
        where: 'userUUID = ?',
        whereArgs: [userUUID],
      );

      if (member.isEmpty) return null;

      final memberResult = MemberInfoDTO.fromMap(member.first).toDomain();

      final result = MemberDTO(
        // Member construction
        userUUID: userResult.userUUID,
        userCode: userResult.userCode,
        firstname: userResult.firstname,
        surname: userResult.surname,
        lastname: userResult.lastname,
        email: userResult.email,
        currentRole: userResult.currentRole,
        gender: memberResult.gender,
        dateOfBirth: memberResult.dateOfBirth,
        age: memberResult.dateOfBirth == null
            ? null
            : ageOn(memberResult.dateOfBirth!, DateTime.now()),
        createdAt: userResult.createdAt
      ).toMemberDomain();

      debugPrint('In db getting member: ${result.toString()}');

      return result;
    } catch (e) {
      throw Exception("Couldn't get current member");
    }
  }

  @override
  Future<void> setGroupID(String userUUID, int? groupID) async { // UC-401: admite null
    try {
      final db = await _db;

      final groupIDModel = {'groupID': groupID};

      await db.update(
        'Members',
        groupIDModel,
        where: 'userUUID = ?',
        whereArgs: [userUUID],
        conflictAlgorithm: .replace,
      );
    } catch (e) {
      throw Exception("Could not set group ID");
    }
  }

  @override
  Future<int?> getGroupID(String userUUID) async {
    try {
      final db = await _db;

      final result = await db.query(
        'Members',
        columns: ['groupID'],
        where: 'userUUID = ?',
        whereArgs: [userUUID],
      );

      if (result.isEmpty || result.first['groupID'] == null) return null;

      final data = result.first['groupID'] as int;

      return data;
    } catch (e) {
      debugPrint(e.toString());
      throw Exception("Couldn't get group ID");
    }
  }

  @override
  Future<int?> getMemberTypeID(String userUUID) async {
    try {
      final db = await _db;

      final result = await db.query(
        'Members',
        columns: ['typeID'],
        where: 'userUUID = ?',
        whereArgs: [userUUID],
      );

      debugPrint(result.toString());

      if (result.isEmpty || result.first['typeID'] == null) return null;

      final data = result.first['typeID'] as int;
      debugPrint('typeID: $data');

      return data;
    } catch (e) {
      debugPrint(e.toString());
      throw Exception("Couldn't get type ID");
    }
  }

  @override
  Future<void> setGender(String userUUID, String gender) async {
    try {
      final db = await _db;

      final genderMap = {'gender': gender};

      await db.update(
        _tableName,
        genderMap,
        where: 'userUUID = ?',
        whereArgs: [userUUID],
        conflictAlgorithm: .replace,
      );

      return;
    } catch (e) {
      debugPrint(e.toString());
      throw Exception("Couldn't set gender");
    }
  }

  @override
  Future<String?> getGender(String userUUID) async {
    try {
      final db = await _db;

      final result = await db.query(
        _tableName,
        where: 'userUUID = ?',
        whereArgs: [userUUID],
      );

      if(result.isEmpty) return null;

      final gender = result.first['gender'] as String?;

      return gender;


    } catch (e) {
      debugPrint(e.toString());
      throw Exception("Couldn't get gender");
    }
  }

  @override
  Future<PersonalInfo> getPersonalInfo(String userUUID) async {
    final db = await _db;
    final result = await db.query(
      _tableName,
      columns: ['gender', 'dateOfBirth'],
      where: 'userUUID = ?',
      whereArgs: [userUUID],
    );
    if (result.isEmpty) return const PersonalInfo();

    final dateOfBirth = result.first['dateOfBirth'] as String?;
    return PersonalInfo(
      gender: result.first['gender'] as String?,
      dateOfBirth: dateOfBirth == null ? null : DateTime.tryParse(dateOfBirth),
    );
  }

  @override
  Future<void> savePersonalInfo(String userUUID, PersonalInfo info) async {
    final db = await _db;
    final date = info.dateOfBirth;
    final values = <String, Object?>{
      'gender': info.gender,
      'dateOfBirth': date == null ? null : isoDay(date),
      'age': date == null ? null : ageOn(date, DateTime.now()),
    };

    final updated = await db.update(
      _tableName,
      values,
      where: 'userUUID = ?',
      whereArgs: [userUUID],
    );
    if (updated == 0) {
      await db.insert(_tableName, {'userUUID': userUUID, ...values});
    }
  }

  @override
  Future<void> delete(String uuid) {
    // TODO: implement delete
    throw UnimplementedError();
  }
}
