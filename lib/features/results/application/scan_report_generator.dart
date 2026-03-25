import 'package:intl/intl.dart';
import 'package:optitrace/features/results/application/plr_feature_summary.dart';
import 'package:optitrace/shared/models/scan_session.dart';

class ScanReportGenerator {
  const ScanReportGenerator();

  String generate({
    required ScanSession session,
    required PlrFeatureSummary summary,
  }) {
    final formatter = DateFormat('yyyy-MM-dd HH:mm:ss');
    return '''
OptiTrace Scan Report
Started: ${formatter.format(session.startedAt)}
Status: ${summary.qualityLabel}
Retry Recommended: ${summary.retryRecommended ? 'Yes' : 'No'}
Retry Reason: ${summary.retryReason ?? 'None'}

Signal Quality
- Samples: ${summary.sampleCount}
- Valid Samples: ${summary.validSampleCount}
- Rejected Samples: ${summary.rejectedSampleCount}
- Low-Confidence Rejections: ${summary.lowConfidenceRejectedSampleCount}
- Longest Valid Run: ${summary.longestValidRun}
- Unstable Segments: ${summary.unstableSegmentCount}
- Face Detection Rate: ${(summary.faceDetectionRate * 100).toStringAsFixed(1)}%
- Average Pupil Confidence: ${_formatConfidence(summary.averagePupilConfidence)}

Pupil Signal
- Selected Eye: ${summary.selectedEyeLabel}
- Eye-span normalized samples: ${summary.eyeSpanNormalizedSampleCount}
- Fallback-normalized samples: ${summary.fallbackNormalizedSampleCount}
- Baseline Pupil Size: ${_format(summary.baselinePupilSize, unit: summary.signalUnitLabel)}
- Baseline Std Dev: ${_format(summary.baselineStabilityStdDev, unit: summary.signalUnitLabel)}
- Baseline Range: ${_format(summary.baselineStabilityRange, unit: summary.signalUnitLabel)}
- Minimum Pupil Size: ${_format(summary.minimumPupilSize, unit: summary.signalUnitLabel)}
- Maximum Pupil Size: ${_format(summary.maximumPupilSize, unit: summary.signalUnitLabel)}
- Estimated Constriction Amplitude: ${_format(summary.estimatedConstrictionAmplitude, unit: summary.signalUnitLabel)}
- Estimated Recovery Delta: ${_format(summary.estimatedRecoveryDelta, unit: summary.signalUnitLabel)}

Biological Features
- Latency to Onset: ${_formatInt(summary.latencyMs, unit: 'ms')}
- Peak Constriction: ${_format(summary.peakConstrictionPercent, unit: '%')}
- Peak Constriction Velocity: ${_format(summary.peakConstrictionVelocityPerSecond, unit: '${summary.signalUnitLabel}/s')}
- Recovery Percent: ${_format(summary.recoveryPercent, unit: '%')}
- Time to 50% Recovery: ${_formatInt(summary.timeToRecoveryMs, unit: 'ms')}

Phase Quality
- Baseline: ${summary.baselinePhase.label}
- Stimulus: ${summary.stimulusPhase.label}
- Recovery: ${summary.recoveryPhase.label}
'''
        .trim();
  }

  String _format(double? value, {required String unit}) {
    if (value == null) {
      return 'n/a';
    }
    return '${value.toStringAsFixed(2)} $unit';
  }

  String _formatConfidence(double? value) {
    if (value == null) {
      return 'n/a';
    }
    return '${(value * 100).toStringAsFixed(1)}%';
  }

  String _formatInt(int? value, {required String unit}) {
    if (value == null) {
      return 'n/a';
    }
    return '$value $unit';
  }
}
