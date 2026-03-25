import 'package:optitrace/features/results/application/history_summary.dart';
import 'package:optitrace/features/results/application/session_result_overview.dart';

class HistoryAnalytics {
  const HistoryAnalytics();

  HistorySummary summarize(List<SessionResultOverview> sessions) {
    final usable = sessions
        .where((session) => session.summary.qualityLabel == 'Usable signal')
        .length;
    final retryRecommended = sessions
        .where((session) => session.summary.retryRecommended)
        .length;
    final amplitudes = sessions
        .map((session) => session.summary.estimatedConstrictionAmplitude)
        .whereType<double>()
        .toList();

    final averageAmplitude = amplitudes.isEmpty
        ? null
        : amplitudes.reduce((a, b) => a + b) / amplitudes.length;

    return HistorySummary(
      totalSessions: sessions.length,
      usableSessions: usable,
      retryRecommendedSessions: retryRecommended,
      averageAmplitude: averageAmplitude,
    );
  }
}
