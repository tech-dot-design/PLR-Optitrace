import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:optitrace/features/startup/application/camera_bootstrap_service.dart';

void main() {
  test('CameraBootstrapService prefers the back camera when available', () async {
    final service = CameraBootstrapService(
      availableCamerasLoader: () async => const [
        CameraDescription(
          name: 'front',
          lensDirection: CameraLensDirection.front,
          sensorOrientation: 0,
        ),
        CameraDescription(
          name: 'back',
          lensDirection: CameraLensDirection.back,
          sensorOrientation: 0,
        ),
      ],
    );

    final preferred = await service.getPreferredCamera();

    expect(preferred.name, 'back');
    expect(preferred.lensDirection, CameraLensDirection.back);
  });

  test('CameraBootstrapService falls back to the front camera', () async {
    final service = CameraBootstrapService(
      availableCamerasLoader: () async => const [
        CameraDescription(
          name: 'front',
          lensDirection: CameraLensDirection.front,
          sensorOrientation: 0,
        ),
      ],
    );

    final preferred = await service.getPreferredCamera();

    expect(preferred.name, 'front');
    expect(preferred.lensDirection, CameraLensDirection.front);
  });
}
