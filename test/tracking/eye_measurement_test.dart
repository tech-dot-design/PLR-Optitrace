import 'package:flutter_test/flutter_test.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';

void main() {
  test('EyeMeasurement preserves stimulus and torch state in maps', () {
    const measurement = EyeMeasurement(
      capturedAtOffsetMs: 120,
      faceDetected: true,
      stimulusActive: true,
      torchActive: false,
      leftEyeRoiX: 10,
      leftEyeRoiY: 20,
      leftEyeRoiWidth: 30,
      leftEyeRoiHeight: 15,
      pupilDiameterPx: 9.5,
      pupilConfidence: 0.84,
      source: 'test',
    );

    final restored = EyeMeasurement.fromMap(measurement.toMap());

    expect(restored.capturedAtOffsetMs, 120);
    expect(restored.faceDetected, isTrue);
    expect(restored.stimulusActive, isTrue);
    expect(restored.torchActive, isFalse);
    expect(restored.leftEyeRoiX, 10);
    expect(restored.leftEyeRoiHeight, 15);
    expect(restored.pupilDiameterPx, 9.5);
    expect(restored.pupilConfidence, 0.84);
  });
}
