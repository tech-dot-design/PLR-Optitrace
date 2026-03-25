import 'package:camera/camera.dart';

class CameraImageLuminanceReader {
  const CameraImageLuminanceReader();

  double? luminanceAt(CameraImage image, int x, int y) {
    switch (image.format.group) {
      case ImageFormatGroup.yuv420:
      case ImageFormatGroup.nv21:
        final plane = image.planes.first;
        final index = y * plane.bytesPerRow + x;
        if (index < 0 || index >= plane.bytes.length) {
          return null;
        }
        return plane.bytes[index].toDouble();
      case ImageFormatGroup.bgra8888:
        final plane = image.planes.first;
        final bytesPerPixel = plane.bytesPerPixel ?? 4;
        final index = y * plane.bytesPerRow + x * bytesPerPixel;
        if (index < 0 || index + 2 >= plane.bytes.length) {
          return null;
        }
        final blue = plane.bytes[index].toDouble();
        final green = plane.bytes[index + 1].toDouble();
        final red = plane.bytes[index + 2].toDouble();
        return (0.114 * blue) + (0.587 * green) + (0.299 * red);
      default:
        return null;
    }
  }
}
