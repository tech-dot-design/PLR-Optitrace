class HistorySummary {
  const HistorySummary({
    required this.totalSessions,
    required this.usableSessions,
    required this.retryRecommendedSessions,
    required this.averageAmplitude,
  });

  final int totalSessions;
  final int usableSessions;
  final int retryRecommendedSessions;
  final double? averageAmplitude;
}
