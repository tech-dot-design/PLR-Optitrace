import 'package:flutter_test/flutter_test.dart';
import 'package:optitrace/features/tracking/application/subject_lock_selector.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';

void main() {
  const selector = SubjectLockSelector();

  test('prefers exact tracking-id lock when it is uniquely available', () {
    final faceIndex = selector.selectFaceIndex(
      candidates: [
        _candidate(faceIndex: 0, trackingId: 10, leftEyeX: 120, rightEyeX: 200),
        _candidate(faceIndex: 1, trackingId: 22, leftEyeX: 340, rightEyeX: 420),
      ],
      imageWidth: 640,
      imageHeight: 480,
      preferredTrackingId: 22,
      previousMeasurement: null,
    );

    expect(faceIndex, 1);
  });

  test('uses previous eye geometry to hold subject continuity', () {
    final previousMeasurement = EyeMeasurement(
      capturedAtOffsetMs: 0,
      faceDetected: true,
      trackingId: 41,
      leftEyeX: 150,
      leftEyeY: 200,
      rightEyeX: 230,
      rightEyeY: 202,
      eyeSpanPx: 80,
      leftEyeRoiX: 126,
      leftEyeRoiY: 182,
      leftEyeRoiWidth: 52,
      leftEyeRoiHeight: 30,
      rightEyeRoiX: 206,
      rightEyeRoiY: 183,
      rightEyeRoiWidth: 50,
      rightEyeRoiHeight: 30,
      source: 'image_assisted_pupil_proxy',
    );

    final faceIndex = selector.selectFaceIndex(
      candidates: [
        _candidate(
          faceIndex: 0,
          trackingId: null,
          leftEyeX: 154,
          leftEyeY: 201,
          rightEyeX: 234,
          rightEyeY: 203,
          leftEyeRoiX: 129,
          leftEyeRoiY: 184,
          rightEyeRoiX: 210,
          rightEyeRoiY: 185,
          boundingBoxLeft: 90,
          boundingBoxTop: 110,
          boundingBoxWidth: 220,
          boundingBoxHeight: 210,
        ),
        _candidate(
          faceIndex: 1,
          trackingId: null,
          leftEyeX: 320,
          leftEyeY: 188,
          rightEyeX: 404,
          rightEyeY: 189,
          leftEyeRoiX: 296,
          leftEyeRoiY: 170,
          rightEyeRoiX: 380,
          rightEyeRoiY: 170,
          boundingBoxLeft: 250,
          boundingBoxTop: 90,
          boundingBoxWidth: 260,
          boundingBoxHeight: 250,
        ),
      ],
      imageWidth: 640,
      imageHeight: 480,
      preferredTrackingId: null,
      previousMeasurement: previousMeasurement,
    );

    expect(faceIndex, 0);
  });

  test('returns null when two candidates remain ambiguous', () {
    final faceIndex = selector.selectFaceIndex(
      candidates: [
        _candidate(
          faceIndex: 0,
          trackingId: null,
          leftEyeX: 220,
          rightEyeX: 300,
          boundingBoxLeft: 150,
          boundingBoxTop: 120,
          boundingBoxWidth: 220,
          boundingBoxHeight: 220,
        ),
        _candidate(
          faceIndex: 1,
          trackingId: null,
          leftEyeX: 228,
          rightEyeX: 308,
          boundingBoxLeft: 158,
          boundingBoxTop: 118,
          boundingBoxWidth: 222,
          boundingBoxHeight: 218,
        ),
      ],
      imageWidth: 640,
      imageHeight: 480,
      preferredTrackingId: null,
      previousMeasurement: null,
    );

    expect(faceIndex, isNull);
  });
}

SubjectCandidate _candidate({
  required int faceIndex,
  required int? trackingId,
  required double leftEyeX,
  double leftEyeY = 200,
  required double rightEyeX,
  double rightEyeY = 200,
  double boundingBoxLeft = 120,
  double boundingBoxTop = 110,
  double boundingBoxWidth = 220,
  double boundingBoxHeight = 220,
  double? leftEyeRoiX,
  double? leftEyeRoiY,
  double? rightEyeRoiX,
  double? rightEyeRoiY,
}) {
  return SubjectCandidate(
    faceIndex: faceIndex,
    boundingBoxLeft: boundingBoxLeft,
    boundingBoxTop: boundingBoxTop,
    boundingBoxWidth: boundingBoxWidth,
    boundingBoxHeight: boundingBoxHeight,
    hasLeftEyeContour: true,
    hasRightEyeContour: true,
    hasLeftEyeLandmark: true,
    hasRightEyeLandmark: true,
    trackingId: trackingId,
    leftEyeX: leftEyeX,
    leftEyeY: leftEyeY,
    rightEyeX: rightEyeX,
    rightEyeY: rightEyeY,
    eyeSpanPx: rightEyeX - leftEyeX,
    leftEyeRoiX: leftEyeRoiX ?? (leftEyeX - 24),
    leftEyeRoiY: leftEyeRoiY ?? (leftEyeY - 18),
    leftEyeRoiWidth: 48,
    leftEyeRoiHeight: 28,
    rightEyeRoiX: rightEyeRoiX ?? (rightEyeX - 24),
    rightEyeRoiY: rightEyeRoiY ?? (rightEyeY - 18),
    rightEyeRoiWidth: 48,
    rightEyeRoiHeight: 28,
  );
}
