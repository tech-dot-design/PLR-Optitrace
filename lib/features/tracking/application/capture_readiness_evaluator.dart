import 'package:optitrace/features/tracking/application/capture_readiness.dart';
import 'package:optitrace/features/results/application/pupil_signal_filter.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';

class CaptureReadinessEvaluator {
  const CaptureReadinessEvaluator();

  CaptureReadiness evaluate(List<EyeMeasurement> measurements) {
    if (measurements.isEmpty) {
      return const CaptureReadiness(
        isReady: false,
        stableSampleCount: 0,
        message:
            'Waiting for the first usable pupil samples. You can still start a scan now.',
      );
    }

    final recent = measurements.length > 8
        ? measurements.sublist(measurements.length - 8)
        : List<EyeMeasurement>.from(measurements);

    var stable = 0;
    var blinkLike = 0;
    var lowConfidence = 0;
    for (final measurement in recent) {
      final leftOpen = measurement.leftEyeOpenProbability ?? 1.0;
      final rightOpen = measurement.rightEyeOpenProbability ?? 1.0;
      final confidence = measurement.pupilConfidence ?? 1.0;
      final valid =
          measurement.faceDetected &&
          measurement.pupilDiameterPx != null &&
          confidence >= PupilSignalFilter.minimumPupilConfidence &&
          leftOpen >= 0.2 &&
          rightOpen >= 0.2;

      if (valid) {
        stable += 1;
      } else {
        stable = 0;
      }

      if (leftOpen < 0.2 || rightOpen < 0.2) {
        blinkLike += 1;
      }

      if (measurement.pupilConfidence != null &&
          confidence < PupilSignalFilter.minimumPupilConfidence) {
        lowConfidence += 1;
      }
    }

    if (stable >= 4) {
      return CaptureReadiness(
        isReady: true,
        stableSampleCount: stable,
        message:
            'Ready to scan. The recent pupil signal is stable enough to start.',
      );
    }

    if (blinkLike >= 2) {
      return CaptureReadiness(
        isReady: false,
        stableSampleCount: stable,
        message:
            'Hold steady and avoid blinking for a stronger signal, or start the scan now if needed.',
      );
    }

    if (lowConfidence >= 2) {
      return CaptureReadiness(
        isReady: false,
        stableSampleCount: stable,
        message:
            'The current pupil estimate is too uncertain. Reduce glare, keep one eye centered, and hold the phone steadier.',
      );
    }

    return CaptureReadiness(
      isReady: false,
      stableSampleCount: stable,
      message:
          'Best results come from centering one eye and holding still until at least 4 stable samples are detected.',
    );
  }
}
