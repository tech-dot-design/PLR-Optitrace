import 'package:flutter_test/flutter_test.dart';
import 'package:optitrace/features/results/application/plr_feature_summary.dart';
import 'package:optitrace/features/results/application/scan_report_generator.dart';
import 'package:optitrace/shared/models/scan_session.dart';

void main() {
  test('ScanReportGenerator includes retry line', () {
    const generator = ScanReportGenerator();
    final session = ScanSession(
      startedAt: DateTime(2026),
      completedAt: DateTime(2026),
      cameraName: 'front',
      lensDirection: 'front',
      stimulusMode: 'screen',
      countdownMs: 3000,
      stimulusStartOffsetMs: 3000,
      stimulusDurationMs: 900,
      recoveryDurationMs: 1800,
      totalDurationMs: 5700,
      previewReady: true,
      status: 'completed',
      notes: 'test',
    );
    const phase = PhaseQualitySummary(
      name: 'Baseline',
      validSampleCount: 3,
      rejectedSampleCount: 0,
      label: 'Stable',
      notes: 'Stable',
    );
    const summary = PlrFeatureSummary(
      sampleCount: 10,
      validSampleCount: 8,
      rejectedSampleCount: 2,
      longestValidRun: 5,
      unstableSegmentCount: 1,
      retryRecommended: true,
      retryReason: 'Retry recommended: test.',
      faceDetectionRate: 0.8,
      lowConfidenceRejectedSampleCount: 2,
      selectedEyeLabel: 'Left',
      eyeSpanNormalizedSampleCount: 7,
      fallbackNormalizedSampleCount: 1,
      baselinePupilSize: 10,
      baselineStabilityStdDev: 0.4,
      baselineStabilityRange: 1.1,
      minimumPupilSize: 8,
      maximumPupilSize: 11,
      estimatedConstrictionAmplitude: 2,
      estimatedRecoveryDelta: 1,
      latencyMs: 180,
      peakConstrictionPercent: 20,
      peakConstrictionVelocityPerSecond: 4.5,
      recoveryPercent: 50,
      timeToRecoveryMs: 700,
      averageEyeOpenProbability: 0.8,
      averagePupilConfidence: 0.72,
      qualityLabel: 'Retry recommended',
      qualityNotes: 'test',
      signalUnitLabel: '% reference scale',
      baselinePhase: phase,
      stimulusPhase: phase,
      recoveryPhase: phase,
    );

    final report = generator.generate(session: session, summary: summary);
    expect(report, contains('Retry Recommended: Yes'));
    expect(report, contains('Baseline: Stable'));
    expect(report, contains('Average Pupil Confidence: 72.0%'));
    expect(report, contains('Selected Eye: Left'));
    expect(report, contains('Eye-span normalized samples: 7'));
    expect(report, contains('Latency to Onset: 180 ms'));
    expect(report, contains('Time to 50% Recovery: 700 ms'));
  });
}
