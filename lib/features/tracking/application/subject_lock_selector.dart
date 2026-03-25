import 'dart:math';

import 'package:optitrace/shared/models/eye_measurement.dart';

class SubjectLockSelector {
  const SubjectLockSelector();

  int? selectFaceIndex({
    required List<SubjectCandidate> candidates,
    required int imageWidth,
    required int imageHeight,
    required int? preferredTrackingId,
    required EyeMeasurement? previousMeasurement,
  }) {
    if (candidates.isEmpty) {
      return null;
    }
    if (candidates.length == 1) {
      return candidates.first.faceIndex;
    }

    if (preferredTrackingId != null) {
      final locked = candidates.where(
        (candidate) => candidate.trackingId == preferredTrackingId,
      );
      if (locked.length == 1) {
        return locked.first.faceIndex;
      }
    }

    final ranked =
        candidates
            .map(
              (candidate) => _RankedSubjectCandidate(
                candidate: candidate,
                score: _scoreCandidate(
                  candidate: candidate,
                  imageWidth: imageWidth,
                  imageHeight: imageHeight,
                  previousMeasurement: previousMeasurement,
                ),
              ),
            )
            .toList()
          ..sort((a, b) => b.score.compareTo(a.score));

    if (ranked.length == 1) {
      return ranked.first.candidate.faceIndex;
    }

    final best = ranked.first;
    final runnerUp = ranked[1];
    final hasContinuitySignal =
        _continuityScore(
          candidate: best.candidate,
          imageWidth: imageWidth,
          imageHeight: imageHeight,
          previousMeasurement: previousMeasurement,
        ) >
        0.0;

    if (best.score >= (runnerUp.score * 1.15) ||
        (best.score - runnerUp.score) >= (hasContinuitySignal ? 0.12 : 0.18)) {
      return best.candidate.faceIndex;
    }

    return null;
  }

  double _scoreCandidate({
    required SubjectCandidate candidate,
    required int imageWidth,
    required int imageHeight,
    required EyeMeasurement? previousMeasurement,
  }) {
    final frameCenterX = imageWidth / 2;
    final frameCenterY = imageHeight / 2;
    final faceCenterX =
        candidate.boundingBoxLeft + (candidate.boundingBoxWidth / 2);
    final faceCenterY =
        candidate.boundingBoxTop + (candidate.boundingBoxHeight / 2);
    final centerDistance = sqrt(
      pow(faceCenterX - frameCenterX, 2) + pow(faceCenterY - frameCenterY, 2),
    );
    final maxDistance = sqrt(pow(frameCenterX, 2) + pow(frameCenterY, 2));
    final centeredness = maxDistance == 0
        ? 1.0
        : 1 - (centerDistance / maxDistance);
    final area = candidate.boundingBoxWidth * candidate.boundingBoxHeight;
    final frameArea = imageWidth * imageHeight;
    final relativeArea = frameArea == 0 ? 0.0 : area / frameArea;
    final contourBonus =
        (candidate.hasLeftEyeContour ? 0.15 : 0.0) +
        (candidate.hasRightEyeContour ? 0.15 : 0.0);
    final landmarkBonus =
        (candidate.hasLeftEyeLandmark ? 0.1 : 0.0) +
        (candidate.hasRightEyeLandmark ? 0.1 : 0.0);
    final continuityBonus = _continuityScore(
      candidate: candidate,
      imageWidth: imageWidth,
      imageHeight: imageHeight,
      previousMeasurement: previousMeasurement,
    );

    return (centeredness.clamp(0.0, 1.0) * 0.45) +
        (relativeArea.clamp(0.0, 1.0) * 0.55) +
        contourBonus +
        landmarkBonus +
        continuityBonus;
  }

  double _continuityScore({
    required SubjectCandidate candidate,
    required int imageWidth,
    required int imageHeight,
    required EyeMeasurement? previousMeasurement,
  }) {
    if (previousMeasurement == null) {
      return 0.0;
    }

    final frameDiagonal = sqrt(
      (imageWidth * imageWidth) + (imageHeight * imageHeight),
    );
    final previousSpan = previousMeasurement.eyeSpanPx;
    final normalizationDistance = max(
      previousSpan != null && previousSpan > 0 ? previousSpan * 2.2 : 0.0,
      frameDiagonal * 0.18,
    );
    if (normalizationDistance <= 0) {
      return 0.0;
    }

    final eyeScores = <double>[];
    final leftEyeScore = _eyeContinuityScore(
      previousX: previousMeasurement.leftEyeX,
      previousY: previousMeasurement.leftEyeY,
      nextX: candidate.leftEyeX,
      nextY: candidate.leftEyeY,
      normalizationDistance: normalizationDistance,
    );
    if (leftEyeScore != null) {
      eyeScores.add(leftEyeScore);
    }

    final rightEyeScore = _eyeContinuityScore(
      previousX: previousMeasurement.rightEyeX,
      previousY: previousMeasurement.rightEyeY,
      nextX: candidate.rightEyeX,
      nextY: candidate.rightEyeY,
      normalizationDistance: normalizationDistance,
    );
    if (rightEyeScore != null) {
      eyeScores.add(rightEyeScore);
    }

    final spanScore = _spanContinuityScore(
      previousSpan: previousSpan,
      nextSpan: candidate.eyeSpanPx,
    );

    if (eyeScores.isEmpty && spanScore == null) {
      return 0.0;
    }

    final positionalScore = eyeScores.isEmpty
        ? null
        : eyeScores.reduce((a, b) => a + b) / eyeScores.length;

    final weighted = <double>[
      if (positionalScore != null) positionalScore * 0.55,
      if (spanScore != null) spanScore * 0.15,
      _roiContinuityScore(
            candidate: candidate,
            previousMeasurement: previousMeasurement,
          ) *
          0.1,
    ];

    if (weighted.isEmpty) {
      return 0.0;
    }

    return weighted.reduce((a, b) => a + b);
  }

  double? _eyeContinuityScore({
    required double? previousX,
    required double? previousY,
    required double? nextX,
    required double? nextY,
    required double normalizationDistance,
  }) {
    if (previousX == null ||
        previousY == null ||
        nextX == null ||
        nextY == null ||
        normalizationDistance <= 0) {
      return null;
    }

    final distance = sqrt(
      pow(nextX - previousX, 2) + pow(nextY - previousY, 2),
    );
    return (1 - (distance / normalizationDistance)).clamp(0.0, 1.0);
  }

  double? _spanContinuityScore({
    required double? previousSpan,
    required double? nextSpan,
  }) {
    if (previousSpan == null ||
        nextSpan == null ||
        previousSpan <= 0 ||
        nextSpan <= 0) {
      return null;
    }

    final delta = (nextSpan - previousSpan).abs();
    return (1 - (delta / (previousSpan * 0.55))).clamp(0.0, 1.0);
  }

  double _roiContinuityScore({
    required SubjectCandidate candidate,
    required EyeMeasurement previousMeasurement,
  }) {
    final left = _singleRoiContinuityScore(
      previousX: previousMeasurement.leftEyeRoiX,
      previousY: previousMeasurement.leftEyeRoiY,
      previousWidth: previousMeasurement.leftEyeRoiWidth,
      previousHeight: previousMeasurement.leftEyeRoiHeight,
      nextX: candidate.leftEyeRoiX,
      nextY: candidate.leftEyeRoiY,
      nextWidth: candidate.leftEyeRoiWidth,
      nextHeight: candidate.leftEyeRoiHeight,
    );
    final right = _singleRoiContinuityScore(
      previousX: previousMeasurement.rightEyeRoiX,
      previousY: previousMeasurement.rightEyeRoiY,
      previousWidth: previousMeasurement.rightEyeRoiWidth,
      previousHeight: previousMeasurement.rightEyeRoiHeight,
      nextX: candidate.rightEyeRoiX,
      nextY: candidate.rightEyeRoiY,
      nextWidth: candidate.rightEyeRoiWidth,
      nextHeight: candidate.rightEyeRoiHeight,
    );
    final scores = [left, right].whereType<double>().toList();
    if (scores.isEmpty) {
      return 0.0;
    }

    return scores.reduce((a, b) => a + b) / scores.length;
  }

  double? _singleRoiContinuityScore({
    required double? previousX,
    required double? previousY,
    required double? previousWidth,
    required double? previousHeight,
    required double? nextX,
    required double? nextY,
    required double? nextWidth,
    required double? nextHeight,
  }) {
    if (previousX == null ||
        previousY == null ||
        previousWidth == null ||
        previousHeight == null ||
        nextX == null ||
        nextY == null ||
        nextWidth == null ||
        nextHeight == null) {
      return null;
    }

    final previousCenterX = previousX + (previousWidth / 2);
    final previousCenterY = previousY + (previousHeight / 2);
    final nextCenterX = nextX + (nextWidth / 2);
    final nextCenterY = nextY + (nextHeight / 2);
    final centerDistance = sqrt(
      pow(nextCenterX - previousCenterX, 2) +
          pow(nextCenterY - previousCenterY, 2),
    );
    final referenceSize = max(
      sqrt((previousWidth * previousWidth) + (previousHeight * previousHeight)),
      1.0,
    );
    final centerScore = (1 - (centerDistance / (referenceSize * 1.6))).clamp(
      0.0,
      1.0,
    );
    final widthScore = (1 - ((nextWidth - previousWidth).abs() / previousWidth))
        .clamp(0.0, 1.0);
    final heightScore =
        (1 - ((nextHeight - previousHeight).abs() / previousHeight)).clamp(
          0.0,
          1.0,
        );

    return (centerScore * 0.5) + (widthScore * 0.25) + (heightScore * 0.25);
  }
}

class SubjectCandidate {
  const SubjectCandidate({
    required this.faceIndex,
    required this.boundingBoxLeft,
    required this.boundingBoxTop,
    required this.boundingBoxWidth,
    required this.boundingBoxHeight,
    required this.hasLeftEyeContour,
    required this.hasRightEyeContour,
    required this.hasLeftEyeLandmark,
    required this.hasRightEyeLandmark,
    required this.trackingId,
    required this.leftEyeX,
    required this.leftEyeY,
    required this.rightEyeX,
    required this.rightEyeY,
    required this.eyeSpanPx,
    required this.leftEyeRoiX,
    required this.leftEyeRoiY,
    required this.leftEyeRoiWidth,
    required this.leftEyeRoiHeight,
    required this.rightEyeRoiX,
    required this.rightEyeRoiY,
    required this.rightEyeRoiWidth,
    required this.rightEyeRoiHeight,
  });

  final int faceIndex;
  final double boundingBoxLeft;
  final double boundingBoxTop;
  final double boundingBoxWidth;
  final double boundingBoxHeight;
  final bool hasLeftEyeContour;
  final bool hasRightEyeContour;
  final bool hasLeftEyeLandmark;
  final bool hasRightEyeLandmark;
  final int? trackingId;
  final double? leftEyeX;
  final double? leftEyeY;
  final double? rightEyeX;
  final double? rightEyeY;
  final double? eyeSpanPx;
  final double? leftEyeRoiX;
  final double? leftEyeRoiY;
  final double? leftEyeRoiWidth;
  final double? leftEyeRoiHeight;
  final double? rightEyeRoiX;
  final double? rightEyeRoiY;
  final double? rightEyeRoiWidth;
  final double? rightEyeRoiHeight;
}

class _RankedSubjectCandidate {
  const _RankedSubjectCandidate({required this.candidate, required this.score});

  final SubjectCandidate candidate;
  final double score;
}
