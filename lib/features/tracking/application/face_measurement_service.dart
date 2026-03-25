import 'dart:math';

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:optitrace/features/tracking/application/eye_region_pupil_estimator.dart';
import 'package:optitrace/features/tracking/application/frame_diagnostics_extractor.dart';
import 'package:optitrace/features/tracking/application/subject_lock_selector.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';

class FaceMeasurementService {
  FaceMeasurementService()
    : _eyeRegionPupilEstimator = const EyeRegionPupilEstimator(),
      _frameDiagnosticsExtractor = const FrameDiagnosticsExtractor(),
      _subjectLockSelector = const SubjectLockSelector(),
      _faceDetector = FaceDetector(
        options: FaceDetectorOptions(
          enableClassification: true,
          enableLandmarks: true,
          enableContours: true,
          enableTracking: true,
          performanceMode: FaceDetectorMode.fast,
          minFaceSize: 0.15,
        ),
      );

  final EyeRegionPupilEstimator _eyeRegionPupilEstimator;
  final FrameDiagnosticsExtractor _frameDiagnosticsExtractor;
  final SubjectLockSelector _subjectLockSelector;
  final FaceDetector _faceDetector;

  Future<EyeMeasurement> measure({
    required InputImage inputImage,
    required CameraImage cameraImage,
    required int capturedAtOffsetMs,
    required bool stimulusActive,
    required bool torchActive,
    int? preferredTrackingId,
    EyeMeasurement? previousMeasurement,
  }) async {
    final faces = await _faceDetector.processImage(inputImage);
    final face = _selectFace(
      faces: faces,
      image: cameraImage,
      preferredTrackingId: preferredTrackingId,
      previousMeasurement: previousMeasurement,
    );
    if (face == null) {
      final frameDiagnostics = _frameDiagnosticsExtractor.extractWholeFrame(
        image: cameraImage,
      );
      return EyeMeasurement(
        capturedAtOffsetMs: capturedAtOffsetMs,
        faceDetected: false,
        stimulusActive: stimulusActive,
        torchActive: torchActive,
        faceBrightnessScore: frameDiagnostics?.faceBrightnessScore,
        focusSharpnessScore: frameDiagnostics?.focusSharpnessScore,
        source: faces.length > 1
            ? 'ambiguous_face_detection'
            : 'mlkit_face_detection',
      );
    }
    final leftEyePoint = _eyePoint(
      landmark: face.landmarks[FaceLandmarkType.leftEye],
      contour: face.contours[FaceContourType.leftEye],
    );
    final rightEyePoint = _eyePoint(
      landmark: face.landmarks[FaceLandmarkType.rightEye],
      contour: face.contours[FaceContourType.rightEye],
    );
    final leftEyeBounds = _contourBounds(
      face.contours[FaceContourType.leftEye],
    );
    final rightEyeBounds = _contourBounds(
      face.contours[FaceContourType.rightEye],
    );

    final eyeSpanPx = leftEyePoint != null && rightEyePoint != null
        ? _distance(leftEyePoint, rightEyePoint)
        : null;
    final frameDiagnostics = _frameDiagnosticsExtractor.extract(
      image: cameraImage,
      region: face.boundingBox,
    );
    final rawLeftPupilEstimate =
        _eyeRegionPupilEstimator.estimate(
          image: cameraImage,
          contour: face.contours[FaceContourType.leftEye],
          eyeOpenProbability: face.leftEyeOpenProbability,
          priorCenter: _priorPupilCenter(
            x: previousMeasurement?.leftPupilX,
            y: previousMeasurement?.leftPupilY,
          ),
          priorDiameterPx: previousMeasurement?.leftPupilDiameterPx,
        ) ??
        _fallbackPupilEstimate(
          contour: face.contours[FaceContourType.leftEye],
          eyeOpenProbability: face.leftEyeOpenProbability,
        );
    final rawRightPupilEstimate =
        _eyeRegionPupilEstimator.estimate(
          image: cameraImage,
          contour: face.contours[FaceContourType.rightEye],
          eyeOpenProbability: face.rightEyeOpenProbability,
          priorCenter: _priorPupilCenter(
            x: previousMeasurement?.rightPupilX,
            y: previousMeasurement?.rightPupilY,
          ),
          priorDiameterPx: previousMeasurement?.rightPupilDiameterPx,
        ) ??
        _fallbackPupilEstimate(
          contour: face.contours[FaceContourType.rightEye],
          eyeOpenProbability: face.rightEyeOpenProbability,
        );
    final leftPupilEstimate = _applyTemporalPlausibility(
      candidate: rawLeftPupilEstimate,
      previousCenter: _priorPupilCenter(
        x: previousMeasurement?.leftPupilX,
        y: previousMeasurement?.leftPupilY,
      ),
      previousDiameterPx: previousMeasurement?.leftPupilDiameterPx,
      currentEyeBounds: leftEyeBounds,
      currentEyeOpenProbability: face.leftEyeOpenProbability,
      previousCapturedAtOffsetMs: previousMeasurement?.capturedAtOffsetMs,
      capturedAtOffsetMs: capturedAtOffsetMs,
    );
    final rightPupilEstimate = _applyTemporalPlausibility(
      candidate: rawRightPupilEstimate,
      previousCenter: _priorPupilCenter(
        x: previousMeasurement?.rightPupilX,
        y: previousMeasurement?.rightPupilY,
      ),
      previousDiameterPx: previousMeasurement?.rightPupilDiameterPx,
      currentEyeBounds: rightEyeBounds,
      currentEyeOpenProbability: face.rightEyeOpenProbability,
      previousCapturedAtOffsetMs: previousMeasurement?.capturedAtOffsetMs,
      capturedAtOffsetMs: capturedAtOffsetMs,
    );
    final pupilDiameterPx = _average([
      leftPupilEstimate?.diameterPx,
      rightPupilEstimate?.diameterPx,
    ]);
    final pupilConfidence = _average([
      leftPupilEstimate?.confidence,
      rightPupilEstimate?.confidence,
    ]);

    return EyeMeasurement(
      capturedAtOffsetMs: capturedAtOffsetMs,
      faceDetected: true,
      stimulusActive: stimulusActive,
      torchActive: torchActive,
      trackingId: face.trackingId,
      leftEyeX: leftEyePoint?.x,
      leftEyeY: leftEyePoint?.y,
      rightEyeX: rightEyePoint?.x,
      rightEyeY: rightEyePoint?.y,
      eyeSpanPx: eyeSpanPx,
      leftEyeRoiX: leftEyeBounds?.left,
      leftEyeRoiY: leftEyeBounds?.top,
      leftEyeRoiWidth: leftEyeBounds?.width,
      leftEyeRoiHeight: leftEyeBounds?.height,
      rightEyeRoiX: rightEyeBounds?.left,
      rightEyeRoiY: rightEyeBounds?.top,
      rightEyeRoiWidth: rightEyeBounds?.width,
      rightEyeRoiHeight: rightEyeBounds?.height,
      leftPupilX: leftPupilEstimate?.center.x,
      leftPupilY: leftPupilEstimate?.center.y,
      rightPupilX: rightPupilEstimate?.center.x,
      rightPupilY: rightPupilEstimate?.center.y,
      leftPupilDiameterPx: leftPupilEstimate?.diameterPx,
      rightPupilDiameterPx: rightPupilEstimate?.diameterPx,
      pupilDiameterPx: pupilDiameterPx,
      leftPupilConfidence: leftPupilEstimate?.confidence,
      rightPupilConfidence: rightPupilEstimate?.confidence,
      pupilConfidence: pupilConfidence,
      faceWidthPx: face.boundingBox.width,
      faceHeightPx: face.boundingBox.height,
      faceBrightnessScore: frameDiagnostics?.faceBrightnessScore,
      focusSharpnessScore: frameDiagnostics?.focusSharpnessScore,
      leftEyeOpenProbability: face.leftEyeOpenProbability,
      rightEyeOpenProbability: face.rightEyeOpenProbability,
      source: (leftPupilEstimate != null || rightPupilEstimate != null)
          ? 'image_assisted_pupil_proxy'
          : 'mlkit_contour_proxy',
    );
  }

  Future<void> close() => _faceDetector.close();

  Point<double>? _eyePoint({
    required FaceLandmark? landmark,
    required FaceContour? contour,
  }) {
    if (landmark != null) {
      return Point<double>(
        landmark.position.x.toDouble(),
        landmark.position.y.toDouble(),
      );
    }

    if (contour == null || contour.points.isEmpty) {
      return null;
    }

    var sumX = 0.0;
    var sumY = 0.0;
    for (final point in contour.points) {
      sumX += point.x.toDouble();
      sumY += point.y.toDouble();
    }

    return Point<double>(
      sumX / contour.points.length,
      sumY / contour.points.length,
    );
  }

  _ContourBounds? _contourBounds(FaceContour? contour) {
    if (contour == null || contour.points.length < 2) {
      return null;
    }

    var minX = contour.points.first.x.toDouble();
    var maxX = contour.points.first.x.toDouble();
    var minY = contour.points.first.y.toDouble();
    var maxY = contour.points.first.y.toDouble();

    for (final point in contour.points) {
      final x = point.x.toDouble();
      final y = point.y.toDouble();
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }

    return _ContourBounds(
      left: minX,
      top: minY,
      width: maxX - minX,
      height: maxY - minY,
    );
  }

  double _distance(Point<double> a, Point<double> b) {
    final dx = a.x - b.x;
    final dy = a.y - b.y;
    return sqrt(dx * dx + dy * dy);
  }

  PupilEstimate? _fallbackPupilEstimate({
    required FaceContour? contour,
    required double? eyeOpenProbability,
  }) {
    if (contour == null || contour.points.length < 4) {
      return null;
    }

    double minX = contour.points.first.x.toDouble();
    double maxX = contour.points.first.x.toDouble();
    double minY = contour.points.first.y.toDouble();
    double maxY = contour.points.first.y.toDouble();
    var sumX = 0.0;
    var sumY = 0.0;

    for (final point in contour.points) {
      final x = point.x.toDouble();
      final y = point.y.toDouble();
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
      sumX += x;
      sumY += y;
    }

    final width = maxX - minX;
    final height = maxY - minY;
    if (width <= 0 || height <= 0) {
      return null;
    }

    final openness = (eyeOpenProbability ?? 0.6).clamp(0.15, 1.0);
    // Inference: without iris landmarks, the best available pupil-specific proxy
    // is a fraction of the eye contour aperture scaled by openness.
    final diameterPx = min(width, height) * (0.45 + (openness * 0.35));

    return PupilEstimate(
      center: Point<double>(
        sumX / contour.points.length,
        sumY / contour.points.length,
      ),
      diameterPx: diameterPx,
      confidence: (0.22 + ((openness - 0.15) / 0.85 * 0.28)).clamp(0.0, 0.5),
    );
  }

  double? _average(List<double?> values) {
    final present = values.whereType<double>().toList();
    if (present.isEmpty) {
      return null;
    }

    return present.reduce((a, b) => a + b) / present.length;
  }

  Point<double>? _priorPupilCenter({required double? x, required double? y}) {
    if (x == null || y == null) {
      return null;
    }
    return Point<double>(x, y);
  }

  PupilEstimate? _applyTemporalPlausibility({
    required PupilEstimate? candidate,
    required Point<double>? previousCenter,
    required double? previousDiameterPx,
    required _ContourBounds? currentEyeBounds,
    required double? currentEyeOpenProbability,
    required int? previousCapturedAtOffsetMs,
    required int capturedAtOffsetMs,
  }) {
    if (candidate == null) {
      return null;
    }
    if (currentEyeBounds == null ||
        currentEyeBounds.width <= 0 ||
        currentEyeBounds.height <= 0) {
      return candidate;
    }

    final openness = (currentEyeOpenProbability ?? 0.6).clamp(0.15, 1.0);
    final minAllowedDiameter = max(currentEyeBounds.height * 0.12, 2.5);
    final maxAllowedDiameter = max(
      currentEyeBounds.height * (0.84 - ((1 - openness) * 0.2)),
      4.0,
    );
    final diameterScore = _boundedScore(
      value: candidate.diameterPx,
      minValue: minAllowedDiameter,
      maxValue: maxAllowedDiameter,
    );
    final centerXScore = _boundedScore(
      value: candidate.center.x,
      minValue: currentEyeBounds.left,
      maxValue: currentEyeBounds.left + currentEyeBounds.width,
    );
    final centerYScore = _boundedScore(
      value: candidate.center.y,
      minValue: currentEyeBounds.top,
      maxValue: currentEyeBounds.top + currentEyeBounds.height,
    );
    var adjustedConfidence =
        candidate.confidence *
        ((diameterScore * 0.45) +
            (centerXScore * 0.275) +
            (centerYScore * 0.275));
    if (diameterScore < 0.1 || centerXScore < 0.08 || centerYScore < 0.08) {
      return null;
    }

    if (previousCenter != null &&
        previousDiameterPx != null &&
        previousDiameterPx > 0 &&
        previousCapturedAtOffsetMs != null &&
        capturedAtOffsetMs > previousCapturedAtOffsetMs) {
      final dtSec =
          (capturedAtOffsetMs - previousCapturedAtOffsetMs).clamp(1, 2000) /
          1000.0;
      final normalizedJump = _normalizedEyeDistance(
        a: previousCenter,
        b: candidate.center,
        bounds: currentEyeBounds,
      );
      final maxNormalizedJump = min(0.85, 0.18 + (dtSec * 0.55));
      final jumpScore = (1 - ((normalizedJump - maxNormalizedJump) / 0.6))
          .clamp(0.0, 1.0);

      final relativeDiameterDelta =
          ((candidate.diameterPx - previousDiameterPx).abs() /
                  max(previousDiameterPx, 1.0))
              .clamp(0.0, 4.0);
      final maxRelativeDelta = min(1.2, 0.12 + (dtSec * 1.1));
      final velocityScore =
          (1 - ((relativeDiameterDelta - maxRelativeDelta) / 0.8)).clamp(
            0.0,
            1.0,
          );
      adjustedConfidence *= ((jumpScore * 0.45) + (velocityScore * 0.55));
      if (jumpScore < 0.12 || velocityScore < 0.1) {
        return null;
      }
    }

    if (adjustedConfidence < 0.05) {
      return null;
    }

    return PupilEstimate(
      center: candidate.center,
      diameterPx: candidate.diameterPx,
      confidence: adjustedConfidence.clamp(0.0, 1.0),
    );
  }

  double _boundedScore({
    required double value,
    required double minValue,
    required double maxValue,
  }) {
    if (value >= minValue && value <= maxValue) {
      return 1.0;
    }
    if (value < minValue) {
      return (1 - ((minValue - value) / max(minValue, 1.0))).clamp(0.0, 1.0);
    }
    return (1 - ((value - maxValue) / max(maxValue, 1.0))).clamp(0.0, 1.0);
  }

  double _normalizedEyeDistance({
    required Point<double> a,
    required Point<double> b,
    required _ContourBounds bounds,
  }) {
    final dx = (a.x - b.x).abs() / max(bounds.width, 1.0);
    final dy = (a.y - b.y).abs() / max(bounds.height, 1.0);
    return sqrt((dx * dx) + (dy * dy));
  }

  Face? _selectFace({
    required List<Face> faces,
    required CameraImage image,
    required int? preferredTrackingId,
    required EyeMeasurement? previousMeasurement,
  }) {
    if (faces.isEmpty) {
      return null;
    }
    if (faces.length == 1) {
      return faces.first;
    }

    final candidates = <SubjectCandidate>[];
    for (var i = 0; i < faces.length; i++) {
      candidates.add(_subjectCandidate(faceIndex: i, face: faces[i]));
    }

    final faceIndex = _subjectLockSelector.selectFaceIndex(
      candidates: candidates,
      imageWidth: image.width,
      imageHeight: image.height,
      preferredTrackingId: preferredTrackingId,
      previousMeasurement: previousMeasurement,
    );
    if (faceIndex == null) {
      return null;
    }

    return faces[faceIndex];
  }

  SubjectCandidate _subjectCandidate({
    required int faceIndex,
    required Face face,
  }) {
    final leftEyeContour = face.contours[FaceContourType.leftEye];
    final rightEyeContour = face.contours[FaceContourType.rightEye];
    final leftEyePoint = _eyePoint(
      landmark: face.landmarks[FaceLandmarkType.leftEye],
      contour: leftEyeContour,
    );
    final rightEyePoint = _eyePoint(
      landmark: face.landmarks[FaceLandmarkType.rightEye],
      contour: rightEyeContour,
    );
    final eyeSpanPx = leftEyePoint != null && rightEyePoint != null
        ? _distance(leftEyePoint, rightEyePoint)
        : null;
    final leftEyeBounds = _contourBounds(leftEyeContour);
    final rightEyeBounds = _contourBounds(rightEyeContour);

    return SubjectCandidate(
      faceIndex: faceIndex,
      boundingBoxLeft: face.boundingBox.left,
      boundingBoxTop: face.boundingBox.top,
      boundingBoxWidth: face.boundingBox.width,
      boundingBoxHeight: face.boundingBox.height,
      hasLeftEyeContour: leftEyeContour != null,
      hasRightEyeContour: rightEyeContour != null,
      hasLeftEyeLandmark: face.landmarks[FaceLandmarkType.leftEye] != null,
      hasRightEyeLandmark: face.landmarks[FaceLandmarkType.rightEye] != null,
      trackingId: face.trackingId,
      leftEyeX: leftEyePoint?.x,
      leftEyeY: leftEyePoint?.y,
      rightEyeX: rightEyePoint?.x,
      rightEyeY: rightEyePoint?.y,
      eyeSpanPx: eyeSpanPx,
      leftEyeRoiX: leftEyeBounds?.left,
      leftEyeRoiY: leftEyeBounds?.top,
      leftEyeRoiWidth: leftEyeBounds?.width,
      leftEyeRoiHeight: leftEyeBounds?.height,
      rightEyeRoiX: rightEyeBounds?.left,
      rightEyeRoiY: rightEyeBounds?.top,
      rightEyeRoiWidth: rightEyeBounds?.width,
      rightEyeRoiHeight: rightEyeBounds?.height,
    );
  }
}

class _ContourBounds {
  const _ContourBounds({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final double left;
  final double top;
  final double width;
  final double height;
}
