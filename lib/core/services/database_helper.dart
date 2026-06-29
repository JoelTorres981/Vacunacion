import 'dart:convert';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:vacunacion/models/sector_model.dart';
import 'package:vacunacion/models/user_model.dart';
import 'package:vacunacion/models/vaccination_record.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('vaccination_campaign.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future _createDB(Database db, int version) async {
    // Sectors Table
    await db.execute('''
      CREATE TABLE sectors (
        id TEXT PRIMARY KEY,
        nombre TEXT NOT NULL,
        descripcion TEXT
      )
    ''');

    // Users Table
    await db.execute('''
      CREATE TABLE users (
        uid TEXT PRIMARY KEY,
        cedula TEXT NOT NULL,
        nombres TEXT NOT NULL,
        apellidos TEXT NOT NULL,
        telefono TEXT,
        email TEXT NOT NULL,
        role TEXT NOT NULL,
        assignedSectors TEXT,
        mustChangePassword INTEGER NOT NULL,
        createdBy TEXT
      )
    ''');

    // Vaccination Records Table
    await db.execute('''
      CREATE TABLE vaccination_records (
        id TEXT PRIMARY KEY,
        ownerName TEXT NOT NULL,
        ownerCedula TEXT NOT NULL,
        ownerPhone TEXT,
        petType TEXT NOT NULL,
        petName TEXT NOT NULL,
        petAge REAL NOT NULL,
        petSex TEXT NOT NULL,
        vaccineName TEXT NOT NULL,
        observations TEXT,
        localPhotoPath TEXT,
        remotePhotoUrl TEXT,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        dateTime TEXT NOT NULL,
        vaccinatorId TEXT NOT NULL,
        vaccinatorName TEXT NOT NULL,
        sectorId TEXT NOT NULL,
        sectorName TEXT NOT NULL,
        syncStatus TEXT NOT NULL
      )
    ''');
  }

  // --- SECTORS CRUD ---
  Future<int> insertSector(SectorModel sector) async {
    final db = await instance.database;
    return await db.insert(
      'sectors',
      sector.toMap()..['id'] = sector.id,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<SectorModel>> getSectors() async {
    final db = await instance.database;
    final result = await db.query('sectors');
    return result.map((json) => SectorModel.fromMap(json, json['id'] as String)).toList();
  }

  Future<int> clearSectors() async {
    final db = await instance.database;
    return await db.delete('sectors');
  }

  Future<int> deleteSector(String id) async {
    final db = await instance.database;
    return await db.delete('sectors', where: 'id = ?', whereArgs: [id]);
  }

  // --- USERS CRUD ---
  Future<int> insertUser(UserModel user) async {
    final db = await instance.database;
    final map = user.toMap();
    map['uid'] = user.uid;
    map['assignedSectors'] = jsonEncode(user.assignedSectors);
    map['mustChangePassword'] = user.mustChangePassword ? 1 : 0;
    
    return await db.insert(
      'users',
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<UserModel?> getUser(String uid) async {
    final db = await instance.database;
    final maps = await db.query(
      'users',
      where: 'uid = ?',
      whereArgs: [uid],
    );

    if (maps.isNotEmpty) {
      final map = Map<String, dynamic>.from(maps.first);
      map['assignedSectors'] = jsonDecode(map['assignedSectors'] ?? '[]');
      map['mustChangePassword'] = map['mustChangePassword'] == 1;
      return UserModel.fromMap(map, map['uid'] as String);
    }
    return null;
  }

  Future<List<UserModel>> getUsers() async {
    final db = await instance.database;
    final result = await db.query('users');
    return result.map((json) {
      final map = Map<String, dynamic>.from(json);
      map['assignedSectors'] = jsonDecode(map['assignedSectors'] ?? '[]');
      map['mustChangePassword'] = map['mustChangePassword'] == 1;
      return UserModel.fromMap(map, map['uid'] as String);
    }).toList();
  }

  // --- VACCINATION RECORDS CRUD ---
  Future<int> insertVaccinationRecord(VaccinationRecord record) async {
    final db = await instance.database;
    return await db.insert(
      'vaccination_records',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<VaccinationRecord>> getVaccinationRecords() async {
    final db = await instance.database;
    final result = await db.query('vaccination_records', orderBy: 'dateTime DESC');
    return result.map((json) => VaccinationRecord.fromMap(json, json['id'] as String)).toList();
  }

  Future<List<VaccinationRecord>> getPendingSyncRecords() async {
    final db = await instance.database;
    final result = await db.query(
      'vaccination_records',
      where: "syncStatus = 'pending'",
    );
    return result.map((json) => VaccinationRecord.fromMap(json, json['id'] as String)).toList();
  }

  Future<int> updateVaccinationRecordSyncStatus(String id, String status, {String? remotePhotoUrl}) async {
    final db = await instance.database;
    final updates = <String, dynamic>{'syncStatus': status};
    if (remotePhotoUrl != null) {
      updates['remotePhotoUrl'] = remotePhotoUrl;
    }
    return await db.update(
      'vaccination_records',
      updates,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteVaccinationRecord(String id) async {
    final db = await instance.database;
    return await db.delete(
      'vaccination_records',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> updateVaccinationRecord(VaccinationRecord record) async {
    final db = await instance.database;
    return await db.update(
      'vaccination_records',
      record.toMap(),
      where: 'id = ?',
      whereArgs: [record.id],
    );
  }

  Future<void> close() async {
    final db = await instance.database;
    db.close();
  }
}
