import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class LocalDb {
  LocalDb._();
  static final LocalDb instance = LocalDb._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = p.join(await getDatabasesPath(), 'cybershield_v1.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE local_scans (
            id TEXT PRIMARY KEY,
            kind TEXT NOT NULL,
            risk_level TEXT,
            risk_score INTEGER,
            offline INTEGER NOT NULL DEFAULT 0,
            analyzed_at TEXT NOT NULL,
            payload_json TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE cached_kv (
            key TEXT PRIMARY KEY,
            value_json TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE tracked_reports (
            tracking_id TEXT PRIMARY KEY,
            tracking_secret TEXT NOT NULL,
            category TEXT NOT NULL,
            status TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  Future<void> saveScan(Map<String, dynamic> scan) async {
    final db = await database;
    await db.insert(
      'local_scans',
      {
        'id': scan['id'] as String,
        'kind': scan['kind'] as String,
        'risk_level': scan['risk_level'],
        'risk_score': scan['risk_score'],
        'offline': scan['offline'] == true ? 1 : 0,
        'analyzed_at': scan['analyzed_at'] as String,
        'payload_json': jsonEncode(scan),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> listScans({int limit = 50}) async {
    final db = await database;
    final rows = await db.query(
      'local_scans',
      orderBy: 'analyzed_at DESC',
      limit: limit,
    );
    return rows
        .map((r) => jsonDecode(r['payload_json'] as String) as Map<String, dynamic>)
        .toList();
  }

  Future<void> clearScans() async {
    final db = await database;
    await db.delete('local_scans');
  }

  Future<void> setCache(String key, dynamic value) async {
    final db = await database;
    await db.insert(
      'cached_kv',
      {
        'key': key,
        'value_json': jsonEncode(value),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<dynamic> getCache(String key) async {
    final db = await database;
    final rows = await db.query('cached_kv', where: 'key = ?', whereArgs: [key]);
    if (rows.isEmpty) return null;
    return jsonDecode(rows.first['value_json'] as String);
  }

  Future<void> saveTrackedReport({
    required String trackingId,
    required String trackingSecret,
    required String category,
    required String status,
  }) async {
    final db = await database;
    await db.insert(
      'tracked_reports',
      {
        'tracking_id': trackingId,
        'tracking_secret': trackingSecret,
        'category': category,
        'status': status,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> listTrackedReports() async {
    final db = await database;
    return db.query('tracked_reports', orderBy: 'created_at DESC');
  }
}
