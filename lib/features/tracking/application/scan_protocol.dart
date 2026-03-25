import 'package:camera/camera.dart';
import 'package:optitrace/features/tracking/application/stimulus_intensity.dart';

class ScanProtocol {
  const ScanProtocol({
    required this.countdownSeconds,
    required this.stimulusDuration,
    required this.recoveryDuration,
  });

  final int countdownSeconds;
  final Duration stimulusDuration;
  final Duration recoveryDuration;

  int get countdownMs => countdownSeconds * 1000;

  Duration stimulusDurationFor(StimulusIntensity intensity) {
    return intensity.stimulusDuration;
  }

  String stimulusModeFor(CameraDescription camera) {
    if (camera.lensDirection == CameraLensDirection.front) {
      return 'Screen';
    }

    return 'Screen + torch';
  }
}

const phaseOneScanProtocol = ScanProtocol(
  countdownSeconds: 3,
  stimulusDuration: Duration(milliseconds: 640),
  recoveryDuration: Duration(milliseconds: 1800),
);
