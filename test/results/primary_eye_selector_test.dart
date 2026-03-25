import 'package:flutter_test/flutter_test.dart';
import 'package:optitrace/features/results/application/primary_eye_selector.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';

void main() {
  test('prefers the eye with stronger confidence and coverage', () {
    const selector = PrimaryEyeSelector();
    final measurements = [
      const EyeMeasurement(
        capturedAtOffsetMs: 0,
        faceDetected: true,
        eyeSpanPx: 40,
        leftPupilDiameterPx: 10,
        rightPupilDiameterPx: 10,
        leftPupilConfidence: 0.85,
        rightPupilConfidence: 0.30,
        leftEyeOpenProbability: 0.9,
        rightEyeOpenProbability: 0.9,
        leftPupilX: 100,
        leftPupilY: 100,
        rightPupilX: 140,
        rightPupilY: 100,
        source: 'test',
      ),
      const EyeMeasurement(
        capturedAtOffsetMs: 100,
        faceDetected: true,
        eyeSpanPx: 40,
        leftPupilDiameterPx: 10,
        rightPupilDiameterPx: 10,
        leftPupilConfidence: 0.82,
        rightPupilConfidence: 0.20,
        leftEyeOpenProbability: 0.9,
        rightEyeOpenProbability: 0.9,
        leftPupilX: 101,
        leftPupilY: 100,
        rightPupilX: 150,
        rightPupilY: 100,
        source: 'test',
      ),
    ];

    final selection = selector.select(measurements);
    expect(selection?.eye, SelectedEye.left);
    expect(selection?.label, 'Left');
  });

  test('returns null when neither eye has a usable signal', () {
    const selector = PrimaryEyeSelector();
    final measurements = [
      const EyeMeasurement(
        capturedAtOffsetMs: 0,
        faceDetected: false,
        source: 'test',
      ),
    ];

    final selection = selector.select(measurements);
    expect(selection, isNull);
  });
}
