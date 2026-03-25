import 'package:camera/camera.dart';

typedef AvailableCamerasLoader = Future<List<CameraDescription>> Function();

class CameraBootstrapService {
  const CameraBootstrapService({
    this.availableCamerasLoader = availableCameras,
  });

  final AvailableCamerasLoader availableCamerasLoader;

  Future<CameraDescription> getPreferredCamera() async {
    final cameras = await availableCamerasLoader();
    if (cameras.isEmpty) {
      throw CameraException(
        'NoCameraAvailable',
        'No device camera is available for OptiTrace.',
      );
    }

    // Inference: the back camera is the better default for the current
    // OptiTrace workflow because it can use the device torch during capture.
    for (final camera in cameras) {
      if (camera.lensDirection == CameraLensDirection.back) {
        return camera;
      }
    }

    for (final camera in cameras) {
      if (camera.lensDirection == CameraLensDirection.front) {
        return camera;
      }
    }

    return cameras.first;
  }
}
