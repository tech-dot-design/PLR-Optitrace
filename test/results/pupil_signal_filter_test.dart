import 'package:flutter_test/flutter_test.dart';
import 'package:optitrace/features/results/application/pupil_signal_filter.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';

void main() {
  test('PupilSignalFilter rejects blink-like samples', () {
    const filter = PupilSignalFilter();
    final samples = [
      const EyeMeasurement(
        capturedAtOffsetMs: 0,
        faceDetected: true,
        pupilDiameterPx: 10,
        eyeSpanPx: 40,
        leftEyeOpenProbability: 0.9,
        rightEyeOpenProbability: 0.9,
        source: 'test',
      ),
      const EyeMeasurement(
        capturedAtOffsetMs: 100,
        faceDetected: true,
        pupilDiameterPx: 9,
        eyeSpanPx: 40,
        leftEyeOpenProbability: 0.1,
        rightEyeOpenProbability: 0.1,
        source: 'test',
      ),
    ];

    final filtered = filter.filter(samples);
    expect(filtered.first.isRejected, isFalse);
    expect(filtered.last.isRejected, isTrue);
    expect(filtered.last.rejectionReason, 'blink');
  });

  test('PupilSignalFilter rejects low-confidence pupil samples', () {
    const filter = PupilSignalFilter();
    final samples = [
      const EyeMeasurement(
        capturedAtOffsetMs: 0,
        faceDetected: true,
        pupilDiameterPx: 10,
        eyeSpanPx: 40,
        pupilConfidence: 0.8,
        leftEyeOpenProbability: 0.9,
        rightEyeOpenProbability: 0.9,
        source: 'test',
      ),
      const EyeMeasurement(
        capturedAtOffsetMs: 100,
        faceDetected: true,
        pupilDiameterPx: 9,
        eyeSpanPx: 40,
        pupilConfidence: 0.2,
        leftEyeOpenProbability: 0.9,
        rightEyeOpenProbability: 0.9,
        source: 'test',
      ),
    ];

    final filtered = filter.filter(samples);
    expect(filtered.first.isRejected, isFalse);
    expect(filtered.last.isRejected, isTrue);
    expect(filtered.last.rejectionReason, 'low_confidence');
  });

  test('PupilSignalFilter normalizes pupil size by eye span', () {
    const filter = PupilSignalFilter();
    final samples = [
      const EyeMeasurement(
        capturedAtOffsetMs: 0,
        faceDetected: true,
        pupilDiameterPx: 12,
        eyeSpanPx: 48,
        leftEyeOpenProbability: 0.9,
        rightEyeOpenProbability: 0.9,
        source: 'test',
      ),
      const EyeMeasurement(
        capturedAtOffsetMs: 100,
        faceDetected: true,
        pupilDiameterPx: 18,
        eyeSpanPx: 72,
        leftEyeOpenProbability: 0.9,
        rightEyeOpenProbability: 0.9,
        source: 'test',
      ),
    ];

    final filtered = filter.filter(samples);
    expect(filtered.first.rawValue, closeTo(25.0, 0.001));
    expect(filtered.last.rawValue, closeTo(25.0, 0.001));
    expect(filtered.first.normalizationSource, 'combined_eye_span');
    expect(filtered.last.normalizationSource, 'combined_eye_span');
  });

  test(
    'PupilSignalFilter weights smoothing toward high-confidence samples',
    () {
      const filter = PupilSignalFilter();
      final samples = [
        const EyeMeasurement(
          capturedAtOffsetMs: 0,
          faceDetected: true,
          leftPupilDiameterPx: 10.0,
          rightPupilDiameterPx: 8.0,
          eyeSpanPx: 40,
          leftPupilConfidence: 0.95,
          rightPupilConfidence: 0.2,
          leftEyeOpenProbability: 0.9,
          rightEyeOpenProbability: 0.9,
          source: 'test',
        ),
        const EyeMeasurement(
          capturedAtOffsetMs: 100,
          faceDetected: true,
          leftPupilDiameterPx: 16.0,
          rightPupilDiameterPx: 8.0,
          eyeSpanPx: 40,
          leftPupilConfidence: 0.4,
          rightPupilConfidence: 0.2,
          leftEyeOpenProbability: 0.9,
          rightEyeOpenProbability: 0.9,
          source: 'test',
        ),
        const EyeMeasurement(
          capturedAtOffsetMs: 200,
          faceDetected: true,
          leftPupilDiameterPx: 10.0,
          rightPupilDiameterPx: 8.0,
          eyeSpanPx: 40,
          leftPupilConfidence: 0.95,
          rightPupilConfidence: 0.2,
          leftEyeOpenProbability: 0.9,
          rightEyeOpenProbability: 0.9,
          source: 'test',
        ),
      ];

      final filtered = filter.filter(samples);
      final middle = filtered[1];

      expect(middle.rawValue, closeTo(40.0, 0.001));
      expect(middle.filteredValue, isNotNull);
      expect(middle.filteredValue!, lessThan(34.0));
      expect(middle.filteredValue!, greaterThan(25.0));
    },
  );
}
