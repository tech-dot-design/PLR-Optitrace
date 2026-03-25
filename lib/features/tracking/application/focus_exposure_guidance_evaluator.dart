import 'package:optitrace/features/tracking/application/capture_calibration_snapshot.dart';
import 'package:optitrace/features/tracking/application/focus_exposure_guidance.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';

class FocusExposureGuidanceEvaluator {
  const FocusExposureGuidanceEvaluator();

  FocusExposureGuidance evaluate({
    required List<EyeMeasurement> measurements,
    required CaptureCalibrationSnapshot? calibrationSnapshot,
  }) {
    final calibrationStatus =
        calibrationSnapshot?.calibrationStatus ?? 'Calibrating';
    if (measurements.isEmpty) {
      return FocusExposureGuidance(
        focusStatus: 'Warming up',
        exposureStatus: 'Warming up',
        calibrationStatus: calibrationStatus,
        operatorMessage:
            'Collecting the first tracked frames so focus and exposure guidance can stabilize.',
      );
    }

    final recent = measurements.length > 8
        ? measurements.sublist(measurements.length - 8)
        : List<EyeMeasurement>.from(measurements);
    final diagnostics = recent.where((measurement) {
      return measurement.faceBrightnessScore != null ||
          measurement.focusSharpnessScore != null;
    }).toList();
    final tracked = recent.where((measurement) => measurement.faceDetected).toList();

    if (diagnostics.isEmpty) {
      return FocusExposureGuidance(
        focusStatus: 'Learning',
        exposureStatus: 'Learning',
        calibrationStatus: calibrationStatus,
        operatorMessage:
            'Collecting live frame diagnostics so focus and exposure guidance can stabilize.',
      );
    }

    final brightnessValues = diagnostics
        .map((measurement) => measurement.faceBrightnessScore)
        .whereType<double>()
        .toList();
    final sharpnessValues = diagnostics
        .map((measurement) => measurement.focusSharpnessScore)
        .whereType<double>()
        .toList();
    final averageBrightness = _average(brightnessValues);
    final averageSharpness = _average(sharpnessValues);
    final brightnessSpread = _spread(brightnessValues);

    var focusStatus = 'Stable';
    var exposureStatus = 'Stable';
    var operatorMessage =
        'Focus and exposure conditions look acceptable for a guided scan.';

    if (averageBrightness == null || averageSharpness == null) {
      focusStatus = 'Learning';
      exposureStatus = 'Learning';
      operatorMessage =
          'Collecting live brightness and sharpness diagnostics from the tracked face.';
    } else if (averageBrightness < 70) {
      exposureStatus = 'Too dark';
      operatorMessage =
          'Increase even front lighting before scanning. Avoid strong backlight behind the subject.';
    } else if (averageBrightness > 185) {
      exposureStatus = 'Too bright';
      operatorMessage =
          'Reduce glare or move out of direct light so the eye region is not overexposed.';
    } else if (brightnessSpread > 30) {
      exposureStatus = 'Unstable';
      operatorMessage =
          'Hold the phone and face steadier until exposure stops shifting between frames.';
    } else if (averageSharpness < 12) {
      focusStatus = 'Soft';
      operatorMessage =
          'Focus looks soft. Hold the phone steadier and keep one eye centered until the detail sharpens.';
    }

    if (tracked.isEmpty) {
      operatorMessage =
          '$operatorMessage Preview is live, but subject tracking has not locked yet. Align the eye closer or use assistance when scanning with the back camera.';
    }

    return FocusExposureGuidance(
      focusStatus: focusStatus,
      exposureStatus: exposureStatus,
      calibrationStatus: calibrationStatus,
      operatorMessage: operatorMessage,
      averageBrightness: averageBrightness,
      averageSharpness: averageSharpness,
    );
  }

  double? _average(List<double> values) {
    if (values.isEmpty) {
      return null;
    }

    return values.reduce((a, b) => a + b) / values.length;
  }

  double _spread(List<double> values) {
    if (values.length < 2) {
      return 0;
    }

    final min = values.reduce((a, b) => a < b ? a : b);
    final max = values.reduce((a, b) => a > b ? a : b);
    return max - min;
  }
}
