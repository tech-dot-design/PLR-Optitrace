import 'package:optitrace/core/database/app_database.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';

class EyeMeasurementRepository {
  const EyeMeasurementRepository();

  Future<void> saveAll({
    required int scanSessionId,
    required List<EyeMeasurement> measurements,
  }) async {
    if (measurements.isEmpty) {
      return;
    }

    final db = await AppDatabase.instance.database;
    final batch = db.batch();

    for (final measurement in measurements) {
      batch.insert(
        'eye_measurements',
        measurement.copyWith(scanSessionId: scanSessionId).toMap(),
      );
    }

    await batch.commit(noResult: true);
  }

  Future<List<EyeMeasurement>> fetchForSession(int scanSessionId) async {
    final db = await AppDatabase.instance.database;
    final maps = await db.query(
      'eye_measurements',
      where: 'scan_session_id = ?',
      whereArgs: [scanSessionId],
      orderBy: 'captured_at_offset_ms ASC',
    );

    return maps.map(EyeMeasurement.fromMap).toList();
  }
}
