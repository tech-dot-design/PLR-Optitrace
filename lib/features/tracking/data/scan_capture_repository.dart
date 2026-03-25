import 'package:optitrace/core/database/app_database.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';
import 'package:optitrace/shared/models/scan_session.dart';

class ScanCaptureRepository {
  const ScanCaptureRepository();

  Future<ScanSession> save({
    required ScanSession session,
    required List<EyeMeasurement> measurements,
  }) async {
    final db = await AppDatabase.instance.database;

    return db.transaction((txn) async {
      final sessionId = await txn.insert('scan_sessions', session.toMap());
      for (final measurement in measurements) {
        await txn.insert(
          'eye_measurements',
          measurement.copyWith(scanSessionId: sessionId).toMap(),
        );
      }

      return session.copyWith(id: sessionId);
    });
  }
}
