import 'dart:math' as math;

import 'package:optitrace/features/results/application/plr_feature_summary.dart';
import 'package:optitrace/features/results/application/pupil_signal_filter.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';
import 'package:optitrace/shared/models/scan_session.dart';

class PlrFeatureExtractor {
  const PlrFeatureExtractor() : _pupilSignalFilter = const PupilSignalFilter();

  static const double _maximumBaselineStdDev = 1.2;
  static const double _maximumBaselineRange = 3.5;

  final PupilSignalFilter _pupilSignalFilter;

  PlrFeatureSummary summarize({
    required ScanSession session,
    required List<EyeMeasurement> measurements,
  }) {
    final totalSamples = measurements.length;
    final detectedSamples = measurements.where((m) => m.faceDetected).toList();
    final filteredSignal = _pupilSignalFilter.filter(measurements);
    final usablePupilSamples = filteredSignal
        .where((sample) => !sample.isRejected && sample.filteredValue != null)
        .toList();
    final longestValidRun = _pupilSignalFilter.longestValidRun(filteredSignal);
    final unstableSegmentCount = _pupilSignalFilter.unstableSegmentCount(
      filteredSignal,
    );

    final baselineSamples = usablePupilSamples
        .where((m) => m.offsetMs < session.stimulusStartOffsetMs)
        .map((m) => m.filteredValue!)
        .toList();

    final stimulusEnd =
        session.stimulusStartOffsetMs + session.stimulusDurationMs;
    final recoveryEnd = stimulusEnd + session.recoveryDurationMs;

    final constrictionSamples = usablePupilSamples
        .where(
          (m) =>
              m.offsetMs >= session.stimulusStartOffsetMs &&
              m.offsetMs <= recoveryEnd,
        )
        .map((m) => m.filteredValue!)
        .toList();

    final recoverySamples = usablePupilSamples
        .where((m) => m.offsetMs > stimulusEnd)
        .map((m) => m.filteredValue!)
        .toList();

    final baseline = _average(baselineSamples);
    final baselineStdDev = _standardDeviation(baselineSamples);
    final baselineRange = _range(baselineSamples);
    final minimum = _min(constrictionSamples);
    final maximum = _max(
      usablePupilSamples.map((m) => m.filteredValue!).toList(),
    );
    final recovery = _average(recoverySamples);

    final amplitide = baseline != null && minimum != null
        ? baseline - minimum
        : null;
    final recoveryDelta = recovery != null && minimum != null
        ? recovery - minimum
        : null;
    final latencyMs = _latencyMs(
      samples: usablePupilSamples,
      stimulusStartOffsetMs: session.stimulusStartOffsetMs,
      recoveryEndOffsetMs: recoveryEnd,
      baseline: baseline,
      amplitude: amplitide,
    );
    final peakConstrictionPercent =
        baseline != null && baseline > 0 && amplitide != null
        ? (amplitide / baseline) * 100
        : null;
    final peakConstrictionVelocityPerSecond = _peakConstrictionVelocity(
      samples: usablePupilSamples,
      stimulusStartOffsetMs: session.stimulusStartOffsetMs,
      recoveryEndOffsetMs: recoveryEnd,
    );
    final recoveryPercent =
        amplitide != null && amplitide > 0 && recoveryDelta != null
        ? (recoveryDelta / amplitide) * 100
        : null;
    final timeToRecoveryMs = _timeToRecoveryMs(
      samples: usablePupilSamples,
      stimulusStartOffsetMs: session.stimulusStartOffsetMs,
      baseline: baseline,
      minimum: minimum,
      amplitude: amplitide,
    );

    final averageEyeOpenProbability = _average(
      detectedSamples
          .expand((m) => [m.leftEyeOpenProbability, m.rightEyeOpenProbability])
          .whereType<double>()
          .toList(),
    );
    final averagePupilConfidence = _average(
      detectedSamples
          .map((m) => m.pupilConfidence)
          .whereType<double>()
          .toList(),
    );
    final selectedEyeLabel =
        filteredSignal
            .map((sample) => sample.selectedEyeLabel)
            .whereType<String>()
            .firstOrNull ??
        'Combined';
    final eyeSpanNormalizedSampleCount = filteredSignal
        .where(
          (sample) => sample.normalizationSource?.contains('eye_span') == true,
        )
        .length;
    final fallbackNormalizedSampleCount = filteredSignal
        .where(
          (sample) =>
              sample.normalizationSource?.contains('face_width_fallback') ==
              true,
        )
        .length;

    final faceDetectionRate = totalSamples == 0
        ? 0.0
        : detectedSamples.length / totalSamples;
    final lowConfidenceRejectedSampleCount = filteredSignal
        .where((sample) => sample.rejectionReason == 'low_confidence')
        .length;
    final baselinePhase = _phaseSummary(
      name: 'Baseline',
      samples: filteredSignal
          .where((s) => s.offsetMs < session.stimulusStartOffsetMs)
          .toList(),
    );
    final stimulusPhase = _phaseSummary(
      name: 'Stimulus',
      samples: filteredSignal
          .where(
            (s) =>
                s.offsetMs >= session.stimulusStartOffsetMs &&
                s.offsetMs <= stimulusEnd,
          )
          .toList(),
    );
    final recoveryPhase = _phaseSummary(
      name: 'Recovery',
      samples: filteredSignal.where((s) => s.offsetMs > stimulusEnd).toList(),
    );
    final retryReason = _retryReason(
      sampleCount: totalSamples,
      validSampleCount: usablePupilSamples.length,
      faceDetectionRate: faceDetectionRate,
      longestValidRun: longestValidRun,
      unstableSegmentCount: unstableSegmentCount,
      amplitude: amplitide,
      latencyMs: latencyMs,
      recoveryPercent: recoveryPercent,
      baselineStdDev: baselineStdDev,
      baselineRange: baselineRange,
      baselinePhase: baselinePhase,
      stimulusPhase: stimulusPhase,
      recoveryPhase: recoveryPhase,
    );

    return PlrFeatureSummary(
      sampleCount: totalSamples,
      validSampleCount: usablePupilSamples.length,
      rejectedSampleCount: filteredSignal
          .where((sample) => sample.isRejected)
          .length,
      longestValidRun: longestValidRun,
      unstableSegmentCount: unstableSegmentCount,
      retryRecommended: retryReason != null,
      retryReason: retryReason,
      faceDetectionRate: faceDetectionRate,
      lowConfidenceRejectedSampleCount: lowConfidenceRejectedSampleCount,
      selectedEyeLabel: selectedEyeLabel,
      eyeSpanNormalizedSampleCount: eyeSpanNormalizedSampleCount,
      fallbackNormalizedSampleCount: fallbackNormalizedSampleCount,
      baselinePupilSize: baseline,
      baselineStabilityStdDev: baselineStdDev,
      baselineStabilityRange: baselineRange,
      minimumPupilSize: minimum,
      maximumPupilSize: maximum,
      estimatedConstrictionAmplitude: amplitide,
      estimatedRecoveryDelta: recoveryDelta,
      latencyMs: latencyMs,
      peakConstrictionPercent: peakConstrictionPercent,
      peakConstrictionVelocityPerSecond: peakConstrictionVelocityPerSecond,
      recoveryPercent: recoveryPercent,
      timeToRecoveryMs: timeToRecoveryMs,
      averageEyeOpenProbability: averageEyeOpenProbability,
      averagePupilConfidence: averagePupilConfidence,
      qualityLabel: _qualityLabel(
        faceDetectionRate: faceDetectionRate,
        sampleCount: totalSamples,
        validSampleCount: usablePupilSamples.length,
        longestValidRun: longestValidRun,
        amplitude: amplitide,
        latencyMs: latencyMs,
        recoveryPercent: recoveryPercent,
        baselineStdDev: baselineStdDev,
        baselineRange: baselineRange,
      ),
      qualityNotes: _qualityNotes(
        faceDetectionRate: faceDetectionRate,
        sampleCount: totalSamples,
        validSampleCount: usablePupilSamples.length,
        retryReason: retryReason,
        lowConfidenceRejectedSampleCount: lowConfidenceRejectedSampleCount,
        averagePupilConfidence: averagePupilConfidence,
        eyeSpanNormalizedSampleCount: eyeSpanNormalizedSampleCount,
        fallbackNormalizedSampleCount: fallbackNormalizedSampleCount,
        baseline: baseline,
        baselineStdDev: baselineStdDev,
        baselineRange: baselineRange,
        minimum: minimum,
        latencyMs: latencyMs,
        recoveryPercent: recoveryPercent,
      ),
      signalUnitLabel: '% reference scale',
      baselinePhase: baselinePhase,
      stimulusPhase: stimulusPhase,
      recoveryPhase: recoveryPhase,
    );
  }

  PhaseQualitySummary _phaseSummary({
    required String name,
    required List<dynamic> samples,
  }) {
    final valid = samples
        .where((sample) => !sample.isRejected && sample.filteredValue != null)
        .length;
    final rejected = samples.where((sample) => sample.isRejected).length;

    final label = valid >= 3
        ? rejected == 0
              ? 'Stable'
              : 'Usable'
        : valid > 0
        ? 'Weak'
        : 'Missing';

    final notes = valid >= 3
        ? rejected == 0
              ? '$name phase captured a stable filtered signal.'
              : '$name phase is usable but includes rejected frames.'
        : valid > 0
        ? '$name phase captured too few valid samples.'
        : '$name phase did not capture a usable pupil signal.';

    return PhaseQualitySummary(
      name: name,
      validSampleCount: valid,
      rejectedSampleCount: rejected,
      label: label,
      notes: notes,
    );
  }

  double? _average(List<double> values) {
    if (values.isEmpty) {
      return null;
    }

    return values.reduce((a, b) => a + b) / values.length;
  }

  double? _min(List<double> values) {
    if (values.isEmpty) {
      return null;
    }
    return values.reduce((a, b) => a < b ? a : b);
  }

  double? _max(List<double> values) {
    if (values.isEmpty) {
      return null;
    }
    return values.reduce((a, b) => a > b ? a : b);
  }

  double? _range(List<double> values) {
    if (values.length < 2) {
      return null;
    }
    final min = _min(values);
    final max = _max(values);
    if (min == null || max == null) {
      return null;
    }
    return max - min;
  }

  double? _standardDeviation(List<double> values) {
    if (values.length < 2) {
      return null;
    }
    final mean = _average(values);
    if (mean == null) {
      return null;
    }
    final squaredDistanceSum = values.fold<double>(
      0,
      (sum, value) => sum + ((value - mean) * (value - mean)),
    );
    return math.sqrt(squaredDistanceSum / values.length);
  }

  int? _latencyMs({
    required List<dynamic> samples,
    required int stimulusStartOffsetMs,
    required int recoveryEndOffsetMs,
    required double? baseline,
    required double? amplitude,
  }) {
    if (baseline == null || amplitude == null || amplitude <= 0) {
      return null;
    }

    final onsetThreshold = baseline - (amplitude * 0.15).clamp(0.08, 1.2);
    for (final sample in samples) {
      if (sample.offsetMs <= stimulusStartOffsetMs ||
          sample.offsetMs > recoveryEndOffsetMs) {
        continue;
      }
      if (sample.filteredValue != null &&
          sample.filteredValue! <= onsetThreshold) {
        return sample.offsetMs - stimulusStartOffsetMs;
      }
    }
    return null;
  }

  double? _peakConstrictionVelocity({
    required List<dynamic> samples,
    required int stimulusStartOffsetMs,
    required int recoveryEndOffsetMs,
  }) {
    double? bestVelocity;
    dynamic previous;
    for (final sample in samples) {
      if (sample.offsetMs < stimulusStartOffsetMs ||
          sample.offsetMs > recoveryEndOffsetMs) {
        continue;
      }
      if (sample.filteredValue == null) {
        continue;
      }
      if (previous != null && previous.filteredValue != null) {
        final dtMs = sample.offsetMs - previous.offsetMs;
        if (dtMs > 0) {
          final delta = previous.filteredValue! - sample.filteredValue!;
          final velocity = (delta / dtMs) * 1000;
          if (bestVelocity == null || velocity > bestVelocity) {
            bestVelocity = velocity;
          }
        }
      }
      previous = sample;
    }
    return bestVelocity;
  }

  int? _timeToRecoveryMs({
    required List<dynamic> samples,
    required int stimulusStartOffsetMs,
    required double? baseline,
    required double? minimum,
    required double? amplitude,
  }) {
    if (baseline == null ||
        minimum == null ||
        amplitude == null ||
        amplitude <= 0) {
      return null;
    }

    // Use half-recovery as the first stable recovery milestone. It is more
    // attainable on short mobile scans than late redilation targets.
    final recoveryTarget = minimum + (amplitude * 0.5);
    final minimumSample = samples
        .where(
          (sample) =>
              sample.offsetMs >= stimulusStartOffsetMs &&
              sample.filteredValue != null &&
              sample.filteredValue == minimum,
        )
        .cast<dynamic>()
        .firstOrNull;
    if (minimumSample == null) {
      return null;
    }

    for (final sample in samples) {
      if (sample.offsetMs < minimumSample.offsetMs ||
          sample.filteredValue == null) {
        continue;
      }
      if (sample.filteredValue! >= recoveryTarget) {
        return sample.offsetMs - minimumSample.offsetMs;
      }
    }
    return null;
  }

  String _qualityLabel({
    required double faceDetectionRate,
    required int sampleCount,
    required int validSampleCount,
    required int longestValidRun,
    required double? amplitude,
    required int? latencyMs,
    required double? recoveryPercent,
    required double? baselineStdDev,
    required double? baselineRange,
  }) {
    if (sampleCount < 5 || validSampleCount < 5 || faceDetectionRate < 0.4) {
      return 'Low confidence';
    }

    if (longestValidRun < 4) {
      return 'Retry recommended';
    }

    if (sampleCount > 0 && sampleCount < 2) {
      return 'Low confidence';
    }

    if (amplitude == null) {
      return 'Partial signal';
    }

    if (_baselineIsUnstable(
      baselineStdDev: baselineStdDev,
      baselineRange: baselineRange,
    )) {
      return 'Retry recommended';
    }

    if (latencyMs == null || recoveryPercent == null) {
      return 'Partial signal';
    }

    if (faceDetectionRate > 0.75 && sampleCount >= 10) {
      return 'Usable signal';
    }

    return 'Needs review';
  }

  String _qualityNotes({
    required double faceDetectionRate,
    required int sampleCount,
    required int validSampleCount,
    required String? retryReason,
    required int lowConfidenceRejectedSampleCount,
    required double? averagePupilConfidence,
    required int eyeSpanNormalizedSampleCount,
    required int fallbackNormalizedSampleCount,
    required double? baseline,
    required double? baselineStdDev,
    required double? baselineRange,
    required double? minimum,
    required int? latencyMs,
    required double? recoveryPercent,
  }) {
    if (sampleCount == 0) {
      return 'No measurements were saved for this session.';
    }

    if (retryReason != null) {
      return retryReason;
    }

    if (faceDetectionRate < 0.4) {
      return 'Face tracking was unstable. Improve alignment and lighting before trusting this scan.';
    }

    if (validSampleCount < 5) {
      return 'Too few valid pupil samples survived filtering. Repeat the scan with steadier alignment.';
    }

    if (lowConfidenceRejectedSampleCount >= 3) {
      return 'Several frames were rejected because the pupil estimate was too uncertain. Reduce glare and keep one eye centered before trusting this scan.';
    }

    if (averagePupilConfidence != null && averagePupilConfidence < 0.5) {
      return 'The scan stayed trackable, but average pupil confidence remained weak. Treat this result cautiously and prefer a cleaner recapture.';
    }

    if (_baselineIsUnstable(
      baselineStdDev: baselineStdDev,
      baselineRange: baselineRange,
    )) {
      return 'The pre-stimulus baseline drifted too much to support reliable physiological interpretation. Reacquire a steadier baseline before trusting this scan.';
    }

    if (fallbackNormalizedSampleCount > eyeSpanNormalizedSampleCount) {
      return 'Most usable samples needed a face-width fallback instead of true eye-span normalization. The values are less trustworthy against distance changes and should be recaptured.';
    }

    if (baseline == null || minimum == null) {
      return 'The scan captured measurements, but the current pupil-proxy signal was incomplete across stimulus timing windows.';
    }

    if (latencyMs == null) {
      return 'The scan did not capture a clear constriction onset, so latency could not be measured reliably.';
    }

    if (recoveryPercent == null) {
      return 'The scan did not capture enough recovery behavior to quantify post-stimulus redilation reliably.';
    }

    return 'This summary is based on an inferred pupil proxy normalized by eye scale, which reduces distance-driven drift compared with raw pixel diameter. It is suitable for pipeline validation, not clinical interpretation.';
  }

  String? _retryReason({
    required int sampleCount,
    required int validSampleCount,
    required double faceDetectionRate,
    required int longestValidRun,
    required int unstableSegmentCount,
    required double? amplitude,
    required int? latencyMs,
    required double? recoveryPercent,
    required double? baselineStdDev,
    required double? baselineRange,
    required PhaseQualitySummary baselinePhase,
    required PhaseQualitySummary stimulusPhase,
    required PhaseQualitySummary recoveryPhase,
  }) {
    if (sampleCount == 0) {
      return 'Retry recommended: no usable samples were captured.';
    }

    if (faceDetectionRate < 0.4) {
      return 'Retry recommended: face tracking was unstable for most of the scan.';
    }

    if (validSampleCount < 5) {
      return 'Retry recommended: too few valid pupil samples survived filtering.';
    }

    if (longestValidRun < 4) {
      return 'Retry recommended: the pupil signal was too fragmented across time.';
    }

    if (unstableSegmentCount >= 3) {
      return 'Retry recommended: repeated blink or track-loss segments interrupted the scan.';
    }

    if (baselinePhase.validSampleCount < 2) {
      return 'Retry recommended: baseline phase was too weak to establish a stable pre-stimulus signal.';
    }

    if (_baselineIsUnstable(
      baselineStdDev: baselineStdDev,
      baselineRange: baselineRange,
    )) {
      return 'Retry recommended: baseline drift was too high to support a reliable pre-stimulus reference.';
    }

    if (stimulusPhase.validSampleCount < 2) {
      return 'Retry recommended: stimulus phase did not capture enough valid pupil samples.';
    }

    if (recoveryPhase.validSampleCount < 2) {
      return 'Retry recommended: recovery phase was too fragmented to assess post-stimulus recovery.';
    }

    if (amplitude == null) {
      return 'Retry recommended: the filtered signal did not produce a stable constriction window.';
    }

    if (latencyMs == null) {
      return 'Retry recommended: constriction onset was too unclear to measure latency.';
    }

    if (recoveryPercent == null) {
      return 'Retry recommended: post-stimulus recovery was too incomplete to measure reliably.';
    }

    return null;
  }

  bool _baselineIsUnstable({
    required double? baselineStdDev,
    required double? baselineRange,
  }) {
    if (baselineStdDev == null || baselineRange == null) {
      return true;
    }
    return baselineStdDev > _maximumBaselineStdDev ||
        baselineRange > _maximumBaselineRange;
  }
}
