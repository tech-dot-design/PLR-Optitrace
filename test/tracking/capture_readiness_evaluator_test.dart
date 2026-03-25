import 'package:flutter_test/flutter_test.dart';
import 'package:optitrace/features/tracking/application/capture_readiness_evaluator.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';

void main() {
  test('CaptureReadinessEvaluator requires stable recent samples', () {
    const evaluator = CaptureReadinessEvaluator();
    final unstable = evaluator.evaluate([
      const EyeMeasurement(
        capturedAtOffsetMs: 0,
        faceDetected: true,
        pupilDiameterPx: 10,
        leftEyeOpenProbability: 0.1,
        rightEyeOpenProbability: 0.1,
        source: 'test',
      ),
    ]);
    expect(unstable.isReady, isFalse);

    final stable = evaluator.evaluate(
      List.generate(
        5,
        (index) => EyeMeasurement(
          capturedAtOffsetMs: index * 100,
          faceDetected: true,
          pupilDiameterPx: 10,
          leftEyeOpenProbability: 0.9,
          rightEyeOpenProbability: 0.9,
          source: 'test',
        ),
      ),
    );
    expect(stable.isReady, isTrue);
  });

  test('CaptureReadinessEvaluator rejects low-confidence runs', () {
    const evaluator = CaptureReadinessEvaluator();
    final readiness = evaluator.evaluate(
      List.generate(
        4,
        (index) => EyeMeasurement(
          capturedAtOffsetMs: index * 100,
          faceDetected: true,
          pupilDiameterPx: 10,
          pupilConfidence: 0.2,
          leftEyeOpenProbability: 0.9,
          rightEyeOpenProbability: 0.9,
          source: 'test',
        ),
      ),
    );

    expect(readiness.isReady, isFalse);
    expect(readiness.message, contains('too uncertain'));
  });
}
