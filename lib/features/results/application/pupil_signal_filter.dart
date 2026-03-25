import 'package:optitrace/features/results/application/filtered_signal_sample.dart';
import 'package:optitrace/features/results/application/primary_eye_selector.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';

class PupilSignalFilter {
  const PupilSignalFilter() : _primaryEyeSelector = const PrimaryEyeSelector();

  static const double minimumPupilConfidence = 0.35;
  static const double minimumEyeSpanPx = 12.0;
  static const double minimumFaceWidthPx = 24.0;
  static const int _smoothingWindowRadius = 2;
  final PrimaryEyeSelector _primaryEyeSelector;

  List<FilteredSignalSample> filter(List<EyeMeasurement> measurements) {
    final primaryEyeSelection = _primaryEyeSelector.select(measurements);
    final raw = <FilteredSignalSample>[];

    for (final measurement in measurements) {
      final rejectionReason = _rejectionReason(
        measurement,
        primaryEyeSelection?.eye,
      );
      final signal = _normalizedSignal(
        measurement,
        preferredEye: primaryEyeSelection?.eye,
      );
      final confidence = _confidence(
        measurement,
        preferredEye: primaryEyeSelection?.eye,
      );
      raw.add(
        FilteredSignalSample(
          offsetMs: measurement.capturedAtOffsetMs,
          rawPixelValue: signal?.rawPixelValue,
          rawValue: signal?.normalizedValue,
          rawConfidence: confidence,
          filteredValue: null,
          isRejected: rejectionReason != null,
          rejectionReason: rejectionReason,
          normalizationSource: signal?.source,
          selectedEyeLabel: primaryEyeSelection?.label,
        ),
      );
    }

    for (var i = 0; i < raw.length; i++) {
      final current = raw[i];
      if (current.isRejected || current.rawValue == null) {
        raw[i] = FilteredSignalSample(
          offsetMs: current.offsetMs,
          rawPixelValue: current.rawPixelValue,
          rawValue: current.rawValue,
          rawConfidence: current.rawConfidence,
          filteredValue: null,
          isRejected: current.isRejected,
          rejectionReason: current.rejectionReason,
          normalizationSource: current.normalizationSource,
          selectedEyeLabel: current.selectedEyeLabel,
        );
        continue;
      }

      var weightedValueSum = 0.0;
      var weightSum = 0.0;
      for (
        var j = i - _smoothingWindowRadius;
        j <= i + _smoothingWindowRadius;
        j++
      ) {
        if (j < 0 || j >= raw.length) {
          continue;
        }
        final candidate = raw[j];
        if (!candidate.isRejected && candidate.rawValue != null) {
          final weight = _smoothingWeight(
            current: current,
            candidate: candidate,
            distanceInSamples: (i - j).abs(),
          );
          if (weight <= 0) {
            continue;
          }
          weightedValueSum += candidate.rawValue! * weight;
          weightSum += weight;
        }
      }

      final filteredValue = weightSum == 0
          ? current.rawValue
          : weightedValueSum / weightSum;

      raw[i] = FilteredSignalSample(
        offsetMs: current.offsetMs,
        rawPixelValue: current.rawPixelValue,
        rawValue: current.rawValue,
        rawConfidence: current.rawConfidence,
        filteredValue: filteredValue,
        isRejected: false,
        rejectionReason: null,
        normalizationSource: current.normalizationSource,
        selectedEyeLabel: current.selectedEyeLabel,
      );
    }

    return raw;
  }

  int longestValidRun(List<FilteredSignalSample> samples) {
    var current = 0;
    var best = 0;
    for (final sample in samples) {
      if (!sample.isRejected && sample.filteredValue != null) {
        current += 1;
        if (current > best) {
          best = current;
        }
      } else {
        current = 0;
      }
    }
    return best;
  }

  int unstableSegmentCount(List<FilteredSignalSample> samples) {
    var count = 0;
    var inRejectedSegment = false;
    for (final sample in samples) {
      if (sample.isRejected) {
        if (!inRejectedSegment) {
          count += 1;
          inRejectedSegment = true;
        }
      } else {
        inRejectedSegment = false;
      }
    }
    return count;
  }

  String? _rejectionReason(
    EyeMeasurement measurement,
    SelectedEye? preferredEye,
  ) {
    final pupilDiameterPx = _pupilDiameter(
      measurement,
      preferredEye: preferredEye,
    );
    if (!measurement.faceDetected || pupilDiameterPx == null) {
      return 'track_loss';
    }

    final openness = _openness(measurement, preferredEye: preferredEye);
    if (openness != null && openness < 0.2) {
      return 'blink';
    }

    if (pupilDiameterPx <= 0) {
      return 'invalid_signal';
    }

    if (_normalizedSignal(measurement, preferredEye: preferredEye) == null) {
      return 'invalid_scale';
    }

    final confidence = _confidence(measurement, preferredEye: preferredEye);
    if (confidence != null && confidence < minimumPupilConfidence) {
      return 'low_confidence';
    }

    return null;
  }

  double _smoothingWeight({
    required FilteredSignalSample current,
    required FilteredSignalSample candidate,
    required int distanceInSamples,
  }) {
    final candidateConfidence = (candidate.rawConfidence ?? 0.5).clamp(
      minimumPupilConfidence,
      1.0,
    );
    final currentConfidence = (current.rawConfidence ?? candidateConfidence)
        .clamp(minimumPupilConfidence, 1.0);
    final confidenceWeight =
        candidateConfidence * candidateConfidence * currentConfidence;
    final sampleDistanceWeight = switch (distanceInSamples) {
      0 => 1.6,
      1 => 1.0,
      2 => 0.55,
      _ => 0.25,
    };
    final timeDeltaMs = (candidate.offsetMs - current.offsetMs).abs();
    final temporalWeight = 1 / (1 + (timeDeltaMs / 120.0));

    return confidenceWeight * sampleDistanceWeight * temporalWeight;
  }

  _NormalizedSignal? _normalizedSignal(
    EyeMeasurement measurement, {
    required SelectedEye? preferredEye,
  }) {
    final pupilDiameterPx = _pupilDiameter(
      measurement,
      preferredEye: preferredEye,
    );
    if (pupilDiameterPx == null || pupilDiameterPx <= 0) {
      return null;
    }

    final eyeSpanPx = measurement.eyeSpanPx;
    if (eyeSpanPx != null && eyeSpanPx >= minimumEyeSpanPx) {
      return _NormalizedSignal(
        rawPixelValue: pupilDiameterPx,
        normalizedValue: (pupilDiameterPx / eyeSpanPx) * 100,
        source:
            '${preferredEye == SelectedEye.left
                ? 'left'
                : preferredEye == SelectedEye.right
                ? 'right'
                : 'combined'}_eye_span',
      );
    }

    final faceWidthPx = measurement.faceWidthPx;
    if (faceWidthPx != null && faceWidthPx >= minimumFaceWidthPx) {
      return _NormalizedSignal(
        rawPixelValue: pupilDiameterPx,
        normalizedValue: (pupilDiameterPx / faceWidthPx) * 100,
        source:
            '${preferredEye == SelectedEye.left
                ? 'left'
                : preferredEye == SelectedEye.right
                ? 'right'
                : 'combined'}_face_width_fallback',
      );
    }

    return null;
  }

  double? _pupilDiameter(
    EyeMeasurement measurement, {
    required SelectedEye? preferredEye,
  }) {
    return switch (preferredEye) {
      SelectedEye.left => measurement.leftPupilDiameterPx,
      SelectedEye.right => measurement.rightPupilDiameterPx,
      null => measurement.pupilDiameterPx,
    };
  }

  double? _confidence(
    EyeMeasurement measurement, {
    required SelectedEye? preferredEye,
  }) {
    return switch (preferredEye) {
      SelectedEye.left => measurement.leftPupilConfidence,
      SelectedEye.right => measurement.rightPupilConfidence,
      null => measurement.pupilConfidence,
    };
  }

  double? _openness(
    EyeMeasurement measurement, {
    required SelectedEye? preferredEye,
  }) {
    return switch (preferredEye) {
      SelectedEye.left => measurement.leftEyeOpenProbability,
      SelectedEye.right => measurement.rightEyeOpenProbability,
      null =>
        [
          measurement.leftEyeOpenProbability,
          measurement.rightEyeOpenProbability,
        ].whereType<double>().fold<double?>(null, (current, value) {
          if (current == null || value < current) {
            return value;
          }
          return current;
        }),
    };
  }
}

class _NormalizedSignal {
  const _NormalizedSignal({
    required this.rawPixelValue,
    required this.normalizedValue,
    required this.source,
  });

  final double rawPixelValue;
  final double normalizedValue;
  final String source;
}
