import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:optitrace/features/tracking/application/scan_protocol.dart';
import 'package:optitrace/features/tracking/application/stimulus_intensity.dart';

void main() {
  test('stimulus intensity profiles increase duration and overlay strength', () {
    expect(
      StimulusIntensity.gentle.stimulusDuration,
      lessThan(StimulusIntensity.medium.stimulusDuration),
    );
    expect(
      StimulusIntensity.medium.stimulusDuration,
      lessThan(StimulusIntensity.strong.stimulusDuration),
    );
    expect(
      StimulusIntensity.gentle.overlayOpacity,
      lessThan(StimulusIntensity.medium.overlayOpacity),
    );
    expect(
      StimulusIntensity.medium.overlayOpacity,
      lessThan(StimulusIntensity.strong.overlayOpacity),
    );
  });

  test('scan protocol returns user-facing stimulus mode labels', () {
    const frontCamera = CameraDescription(
      name: 'front',
      lensDirection: CameraLensDirection.front,
      sensorOrientation: 0,
    );
    const backCamera = CameraDescription(
      name: 'back',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 0,
    );

    expect(phaseOneScanProtocol.stimulusModeFor(frontCamera), 'Screen');
    expect(phaseOneScanProtocol.stimulusModeFor(backCamera), 'Screen + torch');
  });
}
