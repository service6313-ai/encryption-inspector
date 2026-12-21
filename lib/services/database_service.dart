import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../models/inspection_models.dart';

/// Offline-first SQLite service with WAL mode for zero-data-loss field drafts.
class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(dir.path, 'ship_tank_inspector_v2.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        await db.rawQuery('PRAGMA journal_mode = WAL');
        await db.execute('PRAGMA synchronous = NORMAL');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE company_profile (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            company_name TEXT NOT NULL,
            address TEXT,
            phone TEXT,
            email TEXT,
            website TEXT,
            logo_path TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE inspections (
            id TEXT PRIMARY KEY,
            report_title TEXT NOT NULL,
            vessel_name TEXT NOT NULL,
            imo_number TEXT,
            vessel_photo_path TEXT,
            ship_type TEXT NOT NULL,
            class_society TEXT NOT NULL,
            survey_type TEXT NOT NULL,
            client_name TEXT,
            port_location TEXT,
            inspection_date TEXT NOT NULL,
            report_number TEXT,
            job_number TEXT,
            inspector_name TEXT,
            means_of_access TEXT NOT NULL,
            intro_lead TEXT NOT NULL,
            stage1_def TEXT NOT NULL,
            stage2_def TEXT NOT NULL,
            stage3_def TEXT NOT NULL,
            stage4_def TEXT NOT NULL,
            supervisor_locked INTEGER DEFAULT 0,
            updated_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE tank_sections (
            id TEXT PRIMARY KEY,
            inspection_id TEXT NOT NULL,
            space_type TEXT NOT NULL,
            tank_number TEXT NOT NULL,
            side TEXT NOT NULL,
            display_name TEXT NOT NULL,
            inspection_date TEXT NOT NULL,
            frame_bounds TEXT,
            FOREIGN KEY (inspection_id) REFERENCES inspections(id) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE photo_entries (
            id TEXT PRIMARY KEY,
            tank_id TEXT NOT NULL,
            sort_order INTEGER NOT NULL,
            raw_image_path TEXT NOT NULL,
            thumb_image_path TEXT NOT NULL,
            structural_member TEXT NOT NULL,
            member_number TEXT,
            optional_element TEXT,
            finding TEXT,
            quality_stage INTEGER NOT NULL,
            remarks TEXT NOT NULL,
            annotations_json TEXT NOT NULL,
            captured_at TEXT NOT NULL,
            FOREIGN KEY (tank_id) REFERENCES tank_sections(id) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE custom_dropdown_values (
            field_key TEXT NOT NULL,
            value TEXT NOT NULL,
            created_at TEXT NOT NULL,
            PRIMARY KEY (field_key, value)
          )
        ''');

        await db.execute('''
          CREATE TABLE frame_history (
            tank_id TEXT NOT NULL,
            frame_text TEXT NOT NULL,
            used_at TEXT NOT NULL,
            PRIMARY KEY (tank_id, frame_text)
          )
        ''');
      },
    );
    return _db!;
  }

  // --- Company Profile ---
  Future<CompanyProfile> getCompanyProfile() async {
    final db = await database;
    final rows = await db.query('company_profile', where: 'id = 1');
    if (rows.isEmpty) return const CompanyProfile();
    return CompanyProfile.fromMap(rows.first);
  }

  Future<void> saveCompanyProfile(CompanyProfile profile) async {
    final db = await database;
    await db.insert('company_profile', profile.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // --- Inspections ---
  Future<void> upsertInspection(InspectionReport report) async {
    final db = await database;
    await db.insert('inspections', report.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<InspectionReport>> getAllInspections() async {
    final db = await database;
    final rows = await db.query('inspections', orderBy: 'updated_at DESC');
    return rows.map(InspectionReport.fromMap).toList();
  }

  Future<void> deleteInspection(String id) async {
    final db = await database;
    await db.delete('inspections', where: 'id = ?', whereArgs: [id]);
  }

  // --- Tank Sections (WBT Number-Wise, PORT then STBD then CENTRE) ---
  Future<void> upsertTank(TankSection tank) async {
    final db = await database;
    await db.insert('tank_sections', tank.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteTank(String tankId) async {
    final db = await database;
    await db.delete('tank_sections', where: 'id = ?', whereArgs: [tankId]);
  }

  Future<List<TankSection>> getTanksForInspection(String inspectionId) async {
    final db = await database;
    final rows = await db.query(
      'tank_sections',
      where: 'inspection_id = ?',
      whereArgs: [inspectionId],
      orderBy:
          "space_type ASC, CAST(tank_number AS INTEGER) ASC, tank_number ASC, "
          "CASE side WHEN 'PORT' THEN 1 WHEN 'STBD' THEN 2 WHEN 'CENTRE' THEN 3 WHEN 'FWD' THEN 4 ELSE 5 END ASC",
    );
    return rows.map(TankSection.fromMap).toList();
  }

  // --- Photo Entries ---
  Future<void> upsertPhoto(PhotoEntry photo) async {
    final db = await database;
    await db.insert('photo_entries', photo.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    if (photo.memberNumber.trim().isNotEmpty) {
      await db.insert(
        'frame_history',
        {
          'tank_id': photo.tankId,
          'frame_text': photo.memberNumber.trim(),
          'used_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<List<PhotoEntry>> getPhotosForTank(String tankId) async {
    final db = await database;
    final rows = await db.query(
      'photo_entries',
      where: 'tank_id = ?',
      whereArgs: [tankId],
      orderBy: 'sort_order ASC, captured_at ASC',
    );
    return rows.map(PhotoEntry.fromMap).toList();
  }

  Future<void> deletePhoto(String photoId) async {
    final db = await database;
    await db.delete('photo_entries', where: 'id = ?', whereArgs: [photoId]);
  }

  // --- Custom Dropdown Values ---
  Future<void> saveCustomDropdownValue(String fieldKey, String value) async {
    final clean = value.trim();
    if (clean.isEmpty) return;
    final db = await database;
    await db.insert(
      'custom_dropdown_values',
      {
        'field_key': fieldKey,
        'value': clean,
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<String>> getCustomDropdownValues(String fieldKey) async {
    final db = await database;
    final rows = await db.query(
      'custom_dropdown_values',
      where: 'field_key = ?',
      whereArgs: [fieldKey],
      orderBy: 'created_at DESC',
    );
    return rows.map((r) => r['value'] as String).toList();
  }

  // --- Frame Range Auto-Suggestions ---
  Future<List<String>> getFrameSuggestions(String tankId) async {
    final db = await database;
    final rows = await db.query(
      'frame_history',
      where: 'tank_id = ?',
      whereArgs: [tankId],
      orderBy: 'used_at DESC',
      limit: 30,
    );
    return rows.map((r) => r['frame_text'] as String).toList();
  }
}
