import 'dart:math';

import 'package:optitrace/features/results/application/pupil_signal_filter.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';

enum SelectedEye { left, right }

class PrimaryEyeSelection {
  const PrimaryEyeSelection({
    required this.eye,
    required this.leftScore,
    required this.rightScore,
  });

  final SelectedEye eye;
  final double leftScore;
  final double rightScore;

  String get label => eye == SelectedEye.left ? 'Left' : 'Right';
}

class PrimaryEyeSelector {
  const PrimaryEyeSelector();

  PrimaryEyeSelection? select(List<EyeMeasurement> measurements) {
    final leftScore = _scoreEye(measurements, SelectedEye.left);
    final rightScore = _scoreEye(measurements, SelectedEye.right);

    if (leftScore <= 0 && rightScore <= 0) {
      return null;
    }

    return PrimaryEyeSelection(
      eye: leftScore >= rightScore ? SelectedEye.left : SelectedEye.right,
      leftScore: leftScore,
      rightScore: rightScore,
    );
  }

  double _scoreEye(List<EyeMeasurement> measurements, SelectedEye eye) {
    var validCount = 0;
    var confidenceWeightedCoverage = 0.0;
    var confidenceSum = 0.0;
    var opennessSum = 0.0;
    var continuityReward = 0.0;
    var continuityTransitions = 0;
    EyeMeasurement? previous;

    for (final measurement in measurements) {
      final pupilDiameterPx = _pupilDiameter(measurement, eye);
      final confidence = _confidence(measurement, eye) ?? 0.0;
      final openness = _openness(measurement, eye) ?? 1.0;
      final normalized = _normalizedPupilSize(measurement, eye);
      final isValid =
          measurement.faceDetected &&
          pupilDiameterPx != null &&
          pupilDiameterPx > 0 &&
          normalized != null &&
          confidence >= PupilSignalFilter.minimumPupilConfidence &&
          openness >= 0.2;

      if (!isValid) {
        previous = null;
        continue;
      }

      validCount += 1;
      confidenceWeightedCoverage += confidence.clamp(0.0, 1.0);
      confidenceSum += confidence;
      opennessSum += openness.clamp(0.0, 1.0);

      if (previous != null) {
        final continuity = _continuity(previous, measurement, eye);
        if (continuity != null) {
          continuityReward += continuity;
          continuityTransitions += 1;
        }
      }
      previous = measurement;
    }

    if (validCount == 0) {
      return 0.0;
    }

    final averageConfidence = confidenceSum / validCount;
    final averageOpenness = opennessSum / validCount;
    final averageContinuity = continuityTransitions == 0
        ? 0.0
        : continuityReward / continuityTransitions;

    return (validCount * 0.8) +
        (confidenceWeightedCoverage * 0.6) +
        (averageConfidence * 1.5) +
        (averageOpenness * 0.5) +
        (averageContinuity * 1.2);
  }

  double? _normalizedPupilSize(EyeMeasurement measurement, SelectedEye eye) {
    final pupilDiameterPx = _pupilDiameter(measurement, eye);
    if (pupilDiameterPx == null || pupilDiameterPx <= 0) {
      return null;
    }

    final eyeSpanPx = measurement.eyeSpanPx;
    if (eyeSpanPx != null && eyeSpanPx >= PupilSignalFilter.minimumEyeSpanPx) {
      return (pupilDiameterPx / eyeSpanPx) * 100;
    }

    final faceWidthPx = measurement.faceWidthPx;
    if (faceWidthPx != null &&
        faceWidthPx >= PupilSignalFilter.minimumFaceWidthPx) {
      return (pupilDiameterPx / faceWidthPx) * 100;
    }

    return null;
  }

  double? _continuity(
    EyeMeasurement previous,
    EyeMeasurement current,
    SelectedEye eye,
  ) {
    final previousX = eye == SelectedEye.left
        ? previous.leftPupilX
        : previous.rightPupilX;
    final previousY = eye == SelectedEye.left
        ? previous.leftPupilY
        : previous.rightPupilY;
    final currentX = eye == SelectedEye.left
        ? current.leftPupilX
        : current.rightPupilX;
    final currentY = eye == SelectedEye.left
        ? current.leftPupilY
        : current.rightPupilY;
    final referenceSpan = current.eyeSpanPx ?? previous.eyeSpanPx;
    if (previousX == null ||
        previousY == null ||
        currentX == null ||
        currentY == null ||
        referenceSpan == null ||
        referenceSpan <= 0) {
      return null;
    }

    final distance = sqrt(
      pow(currentX - previousX, 2) + pow(currentY - previousY, 2),
    );
    return (1 - (distance / (referenceSpan * 0.45))).clamp(0.0, 1.0);
  }

  double? _pupilDiameter(EyeMeasurement measurement, SelectedEye eye) {
    return eye == SelectedEye.left
        ? measurement.leftPupilDiameterPx
        : measurement.rightPupilDiameterPx;
  }

  double? _confidence(EyeMeasurement measurement, SelectedEye eye) {
    return eye == SelectedEye.left
        ? measurement.leftPupilConfidence
        : measurement.rightPupilConfidence;
  }

  double? _openness(EyeMeasurement measurement, SelectedEye eye) {
    return eye == SelectedEye.left
        ? measurement.leftEyeOpenProbability
        : measurement.rightEyeOpenProbability;
  }
}
