import 'package:flutter_test/flutter_test.dart';
import 'package:optitrace/features/tracking/application/capture_calibration_snapshot.dart';
import 'package:optitrace/features/tracking/application/focus_exposure_guidance_evaluator.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';

void main() {
  const evaluator = FocusExposureGuidanceEvaluator();
  const snapshot = CaptureCalibrationSnapshot(
    focusMode: 'auto',
    exposureMode: 'auto',
    focusPointSupported: true,
    exposurePointSupported: true,
    centerFocusPointApplied: true,
    centerExposurePointApplied: true,
    minExposureOffset: -2,
    maxExposureOffset: 2,
    exposureOffsetStepSize: 0.5,
    appliedExposureOffset: 0,
  );

  test('reports warmup when no measurements exist', () {
    final guidance = evaluator.evaluate(
      measurements: const [],
      calibrationSnapshot: snapshot,
    );

    expect(guidance.focusStatus, 'Warming up');
    expect(guidance.exposureStatus, 'Warming up');
    expect(guidance.calibrationStatus, 'Centered auto');
  });

  test('flags dark exposure conditions', () {
    final guidance = evaluator.evaluate(
      measurements: List<EyeMeasurement>.generate(
        5,
        (index) => EyeMeasurement(
          capturedAtOffsetMs: index * 33,
          faceDetected: true,
          pupilDiameterPx: 12,
          faceBrightnessScore: 45,
          focusSharpnessScore: 18,
          source: 'test',
        ),
      ),
      calibrationSnapshot: snapshot,
    );

    expect(guidance.exposureStatus, 'Too dark');
    expect(guidance.operatorMessage, contains('Increase even front lighting'));
  });

  test('flags soft focus when exposure is otherwise stable', () {
    final guidance = evaluator.evaluate(
      measurements: List<EyeMeasurement>.generate(
        5,
        (index) => EyeMeasurement(
          capturedAtOffsetMs: index * 33,
          faceDetected: true,
          pupilDiameterPx: 12,
          faceBrightnessScore: 120,
          focusSharpnessScore: 6,
          source: 'test',
        ),
      ),
      calibrationSnapshot: snapshot,
    );

    expect(guidance.focusStatus, 'Soft');
    expect(guidance.exposureStatus, 'Stable');
    expect(guidance.operatorMessage, contains('Focus looks soft'));
  });

  test('keeps guidance active from frame diagnostics before subject lock', () {
    final guidance = evaluator.evaluate(
      measurements: List<EyeMeasurement>.generate(
        5,
        (index) => EyeMeasurement(
          capturedAtOffsetMs: index * 33,
          faceDetected: false,
          faceBrightnessScore: 110,
          focusSharpnessScore: 16,
          source: 'test',
        ),
      ),
      calibrationSnapshot: snapshot,
    );

    expect(guidance.focusStatus, 'Stable');
    expect(guidance.exposureStatus, 'Stable');
    expect(guidance.operatorMessage, contains('Preview is live'));
  });
}
