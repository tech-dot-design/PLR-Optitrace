class PupilSample {
  final double time;
  final double pupilPx;
  final double totalPx;
  final double ambientLum;
  const PupilSample(this.time, this.pupilPx, this.totalPx, this.ambientLum);
  double get pupilRatio {
    if (totalPx == 0) return 0;
    final raw  = pupilPx / totalPx;
    final norm = (ambientLum / 255.0).clamp(0.01, 1.0);
    return (raw / norm).clamp(0.0, 1.0);
  }
}

class ScanResult {
  final List<PupilSample> samples;
  final double flashTime;
  final double flashEndTime;
  final double flashDuration;
  final double preFlashPupilSize;
  final double duringFlashPupilSize;
  final double postFlashMinSize;
  final double postFlashRecovery;
  final double baseline;
  final double ambientLum;
  final double constrictionAbs;
  final double constrictionPct;
  final double latency;
  final double recoveryTime;
  final double score;

  const ScanResult({
    required this.samples,
    required this.flashTime,
    required this.flashEndTime,
    required this.flashDuration,
    required this.preFlashPupilSize,
    required this.duringFlashPupilSize,
    required this.postFlashMinSize,
    required this.postFlashRecovery,
    required this.baseline,
    required this.ambientLum,
    required this.constrictionAbs,
    required this.constrictionPct,
    required this.latency,
    required this.recoveryTime,
    required this.score,
  });

  RiskLevel get riskLevel {
    if (score >= 65) return RiskLevel.high;
    if (score >= 35) return RiskLevel.moderate;
    return RiskLevel.low;
  }

  bool get didPupilReact => constrictionPct >= 10.0;
}

enum RiskLevel { low, moderate, high }