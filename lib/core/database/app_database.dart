import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    final documentsDirectory = await getApplicationDocumentsDirectory();
    final databasePath = path.join(documentsDirectory.path, 'optitrace.db');

    _database = await openDatabase(
      databasePath,
      version: 6,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE scan_sessions(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            started_at TEXT NOT NULL,
            completed_at TEXT NOT NULL,
            camera_name TEXT NOT NULL,
            lens_direction TEXT NOT NULL,
            stimulus_mode TEXT NOT NULL,
            countdown_ms INTEGER NOT NULL,
            stimulus_start_offset_ms INTEGER NOT NULL,
            stimulus_duration_ms INTEGER NOT NULL,
            recovery_duration_ms INTEGER NOT NULL,
            total_duration_ms INTEGER NOT NULL,
            preview_ready INTEGER NOT NULL,
            status TEXT NOT NULL,
            notes TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE eye_measurements(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            scan_session_id INTEGER NOT NULL,
            captured_at_offset_ms INTEGER NOT NULL,
            face_detected INTEGER NOT NULL,
            stimulus_active INTEGER,
            torch_active INTEGER,
            tracking_id INTEGER,
            left_eye_x REAL,
            left_eye_y REAL,
            right_eye_x REAL,
            right_eye_y REAL,
            eye_span_px REAL,
            left_eye_roi_x REAL,
            left_eye_roi_y REAL,
            left_eye_roi_width REAL,
            left_eye_roi_height REAL,
            right_eye_roi_x REAL,
            right_eye_roi_y REAL,
            right_eye_roi_width REAL,
            right_eye_roi_height REAL,
            left_pupil_x REAL,
            left_pupil_y REAL,
            right_pupil_x REAL,
            right_pupil_y REAL,
            left_pupil_diameter_px REAL,
            right_pupil_diameter_px REAL,
            pupil_diameter_px REAL,
            left_pupil_confidence REAL,
            right_pupil_confidence REAL,
            pupil_confidence REAL,
            face_width_px REAL,
            face_height_px REAL,
            face_brightness_score REAL,
            focus_sharpness_score REAL,
            left_eye_open_probability REAL,
            right_eye_open_probability REAL,
            source TEXT NOT NULL,
            FOREIGN KEY(scan_session_id) REFERENCES scan_sessions(id) ON DELETE CASCADE
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE TABLE eye_measurements(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              scan_session_id INTEGER NOT NULL,
              captured_at_offset_ms INTEGER NOT NULL,
              face_detected INTEGER NOT NULL,
              stimulus_active INTEGER,
              torch_active INTEGER,
              tracking_id INTEGER,
              left_eye_x REAL,
              left_eye_y REAL,
              right_eye_x REAL,
              right_eye_y REAL,
              eye_span_px REAL,
              left_eye_roi_x REAL,
              left_eye_roi_y REAL,
              left_eye_roi_width REAL,
              left_eye_roi_height REAL,
              right_eye_roi_x REAL,
              right_eye_roi_y REAL,
              right_eye_roi_width REAL,
              right_eye_roi_height REAL,
              left_pupil_x REAL,
              left_pupil_y REAL,
              right_pupil_x REAL,
              right_pupil_y REAL,
              left_pupil_diameter_px REAL,
              right_pupil_diameter_px REAL,
              pupil_diameter_px REAL,
              left_pupil_confidence REAL,
              right_pupil_confidence REAL,
              pupil_confidence REAL,
              face_width_px REAL,
              face_height_px REAL,
              face_brightness_score REAL,
              focus_sharpness_score REAL,
              left_eye_open_probability REAL,
              right_eye_open_probability REAL,
              source TEXT NOT NULL,
              FOREIGN KEY(scan_session_id) REFERENCES scan_sessions(id) ON DELETE CASCADE
            )
          ''');
        }
        if (oldVersion < 3) {
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN left_pupil_x REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN left_pupil_y REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN right_pupil_x REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN right_pupil_y REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN left_pupil_diameter_px REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN right_pupil_diameter_px REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN pupil_diameter_px REAL',
          );
        }
        if (oldVersion < 4) {
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN face_brightness_score REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN focus_sharpness_score REAL',
          );
        }
        if (oldVersion < 5) {
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN stimulus_active INTEGER',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN torch_active INTEGER',
          );
        }
        if (oldVersion < 6) {
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN left_eye_roi_x REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN left_eye_roi_y REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN left_eye_roi_width REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN left_eye_roi_height REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN right_eye_roi_x REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN right_eye_roi_y REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN right_eye_roi_width REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN right_eye_roi_height REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN left_pupil_confidence REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN right_pupil_confidence REAL',
          );
          await db.execute(
            'ALTER TABLE eye_measurements ADD COLUMN pupil_confidence REAL',
          );
        }
      },
    );

    return _database!;
  }
}
