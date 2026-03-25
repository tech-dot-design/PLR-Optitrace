class PlrFeatureSummary {
  const PlrFeatureSummary({
    required this.sampleCount,
    required this.validSampleCount,
    required this.rejectedSampleCount,
    required this.longestValidRun,
    required this.unstableSegmentCount,
    required this.retryRecommended,
    required this.retryReason,
    required this.faceDetectionRate,
    required this.lowConfidenceRejectedSampleCount,
    required this.selectedEyeLabel,
    required this.eyeSpanNormalizedSampleCount,
    required this.fallbackNormalizedSampleCount,
    required this.baselinePupilSize,
    required this.baselineStabilityStdDev,
    required this.baselineStabilityRange,
    required this.minimumPupilSize,
    required this.maximumPupilSize,
    required this.estimatedConstrictionAmplitude,
    required this.estimatedRecoveryDelta,
    required this.latencyMs,
    required this.peakConstrictionPercent,
    required this.peakConstrictionVelocityPerSecond,
    required this.recoveryPercent,
    required this.timeToRecoveryMs,
    required this.averageEyeOpenProbability,
    required this.averagePupilConfidence,
    required this.qualityLabel,
    required this.qualityNotes,
    required this.signalUnitLabel,
    required this.baselinePhase,
    required this.stimulusPhase,
    required this.recoveryPhase,
  });

  final int sampleCount;
  final int validSampleCount;
  final int rejectedSampleCount;
  final int longestValidRun;
  final int unstableSegmentCount;
  final bool retryRecommended;
  final String? retryReason;
  final double faceDetectionRate;
  final int lowConfidenceRejectedSampleCount;
  final String selectedEyeLabel;
  final int eyeSpanNormalizedSampleCount;
  final int fallbackNormalizedSampleCount;
  final double? baselinePupilSize;
  final double? baselineStabilityStdDev;
  final double? baselineStabilityRange;
  final double? minimumPupilSize;
  final double? maximumPupilSize;
  final double? estimatedConstrictionAmplitude;
  final double? estimatedRecoveryDelta;
  final int? latencyMs;
  final double? peakConstrictionPercent;
  final double? peakConstrictionVelocityPerSecond;
  final double? recoveryPercent;
  final int? timeToRecoveryMs;
  final double? averageEyeOpenProbability;
  final double? averagePupilConfidence;
  final String qualityLabel;
  final String qualityNotes;
  final String signalUnitLabel;
  final PhaseQualitySummary baselinePhase;
  final PhaseQualitySummary stimulusPhase;
  final PhaseQualitySummary recoveryPhase;
}

class PhaseQualitySummary {
  const PhaseQualitySummary({
    required this.name,
    required this.validSampleCount,
    required this.rejectedSampleCount,
    required this.label,
    required this.notes,
  });

  final String name;
  final int validSampleCount;
  final int rejectedSampleCount;
  final String label;
  final String notes;
}
