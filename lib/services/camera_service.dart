// ─────────────────────────────────────────────────────────────────
//  services/camera_service.dart
//  Wraps CameraController lifecycle so CameraScreen stays lean.
// ─────────────────────────────────────────────────────────────────
import 'package:camera/camera.dart';

class CameraService {
  CameraController? controller;

  /// Initialise the rear camera at medium resolution.
  Future<void> init() async {
    final cameras = await availableCameras();
    final backCam = cameras.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );

    controller = CameraController(
      backCam,
      ResolutionPreset.medium,
      enableAudio: false,
    );

    await controller!.initialize();
  }

  bool get isReady =>
      controller != null && controller!.value.isInitialized;

  Future<void> setTorch(bool on) async {
    if (!isReady) return;
    await controller!.setFlashMode(on ? FlashMode.torch : FlashMode.off);
  }

  void dispose() {
    controller?.dispose();
  }
}