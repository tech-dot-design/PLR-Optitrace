import 'package:optitrace/core/database/app_database.dart';
import 'package:optitrace/shared/models/scan_session.dart';

class ScanSessionRepository {
  const ScanSessionRepository();

  Future<ScanSession> save(ScanSession session) async {
    final db = await AppDatabase.instance.database;
    final id = await db.insert('scan_sessions', session.toMap());
    return session.copyWith(id: id);
  }

  Future<List<ScanSession>> fetchRecent({int limit = 5}) async {
    final db = await AppDatabase.instance.database;
    final maps = await db.query(
      'scan_sessions',
      orderBy: 'started_at DESC',
      limit: limit,
    );

    return maps.map(ScanSession.fromMap).toList();
  }

  Future<ScanSession?> fetchLatest() async {
    final sessions = await fetchRecent(limit: 1);
    if (sessions.isEmpty) {
      return null;
    }

    return sessions.first;
  }
}
