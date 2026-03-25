import 'package:flutter_test/flutter_test.dart';
import 'package:optitrace/features/results/application/plr_feature_extractor.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';
import 'package:optitrace/shared/models/scan_session.dart';

void main() {
  test('PlrFeatureExtractor recommends retry for fragmented signal', () {
    const extractor = PlrFeatureExtractor();
    final session = ScanSession(
      startedAt: DateTime(2026),
      completedAt: DateTime(2026),
      cameraName: 'front',
      lensDirection: 'front',
      stimulusMode: 'screen',
      countdownMs: 3000,
      stimulusStartOffsetMs: 3000,
      stimulusDurationMs: 900,
      recoveryDurationMs: 1800,
      totalDurationMs: 5700,
      previewReady: true,
      status: 'completed',
      notes: 'test',
    );

    final measurements = [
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
        faceDetected: false,
        source: 'test',
      ),
      const EyeMeasurement(
        capturedAtOffsetMs: 200,
        faceDetected: true,
        pupilDiameterPx: 9,
        eyeSpanPx: 40,
        leftEyeOpenProbability: 0.9,
        rightEyeOpenProbability: 0.9,
        source: 'test',
      ),
    ];

    final summary = extractor.summarize(
      session: session,
      measurements: measurements,
    );

    expect(summary.retryRecommended, isTrue);
    expect(summary.retryReason, isNotNull);
  });

  test(
    'PlrFeatureExtractor derives biological features from normalized trace',
    () {
      const extractor = PlrFeatureExtractor();
      final session = ScanSession(
        startedAt: DateTime(2026),
        completedAt: DateTime(2026),
        cameraName: 'back',
        lensDirection: 'back',
        stimulusMode: 'screen + torch',
        countdownMs: 3000,
        stimulusStartOffsetMs: 300,
        stimulusDurationMs: 300,
        recoveryDurationMs: 800,
        totalDurationMs: 1400,
        previewReady: true,
        status: 'completed',
        notes: 'test',
      );

      final measurements = [
        _measurement(offset: 0, leftDiameter: 12),
        _measurement(offset: 100, leftDiameter: 12),
        _measurement(offset: 200, leftDiameter: 12),
        _measurement(offset: 300, leftDiameter: 11.8),
        _measurement(offset: 400, leftDiameter: 10.8),
        _measurement(offset: 500, leftDiameter: 9.6),
        _measurement(offset: 700, leftDiameter: 10.5),
        _measurement(offset: 900, leftDiameter: 11.1),
        _measurement(offset: 1100, leftDiameter: 11.6),
      ];

      final summary = extractor.summarize(
        session: session,
        measurements: measurements,
      );

      expect(summary.selectedEyeLabel, 'Left');
      expect(summary.latencyMs, 100);
      expect(summary.peakConstrictionPercent, greaterThan(10.0));
      expect(summary.peakConstrictionPercent, lessThan(18.0));
      expect(summary.peakConstrictionVelocityPerSecond, greaterThan(5.0));
      expect(summary.recoveryPercent, greaterThan(30.0));
      expect(summary.timeToRecoveryMs, isNotNull);
      expect(summary.timeToRecoveryMs, greaterThan(0));
      expect(summary.retryRecommended, isFalse);
    },
  );

  test('PlrFeatureExtractor recommends retry for unstable baseline', () {
    const extractor = PlrFeatureExtractor();
    final session = ScanSession(
      startedAt: DateTime(2026),
      completedAt: DateTime(2026),
      cameraName: 'back',
      lensDirection: 'back',
      stimulusMode: 'screen + torch',
      countdownMs: 3000,
      stimulusStartOffsetMs: 300,
      stimulusDurationMs: 300,
      recoveryDurationMs: 800,
      totalDurationMs: 1400,
      previewReady: true,
      status: 'completed',
      notes: 'test',
    );

    final measurements = [
      _measurement(offset: 0, leftDiameter: 10.0),
      _measurement(offset: 100, leftDiameter: 13.0),
      _measurement(offset: 200, leftDiameter: 9.0),
      _measurement(offset: 300, leftDiameter: 8.8),
      _measurement(offset: 400, leftDiameter: 8.2),
      _measurement(offset: 500, leftDiameter: 7.8),
      _measurement(offset: 700, leftDiameter: 8.4),
      _measurement(offset: 900, leftDiameter: 8.9),
      _measurement(offset: 1100, leftDiameter: 9.2),
    ];

    final summary = extractor.summarize(
      session: session,
      measurements: measurements,
    );

    expect(summary.baselineStabilityStdDev, isNotNull);
    expect(summary.baselineStabilityRange, isNotNull);
    expect(summary.retryRecommended, isTrue);
    expect(summary.retryReason, contains('baseline drift was too high'));
  });
}

EyeMeasurement _measurement({
  required int offset,
  required double leftDiameter,
}) {
  return EyeMeasurement(
    capturedAtOffsetMs: offset,
    faceDetected: true,
    leftPupilDiameterPx: leftDiameter,
    rightPupilDiameterPx: 8,
    leftPupilConfidence: 0.9,
    rightPupilConfidence: 0.2,
    leftEyeOpenProbability: 0.95,
    rightEyeOpenProbability: 0.95,
    leftPupilX: 100 + (offset / 1000),
    leftPupilY: 120,
    rightPupilX: 140 + (offset / 1000),
    rightPupilY: 120,
    eyeSpanPx: 40,
    faceWidthPx: 120,
    source: 'test',
  );
}
