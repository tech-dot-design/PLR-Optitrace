import 'dart:typed_data';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class InputImageFactory {
  const InputImageFactory();

  InputImage? fromCameraImage({
    required CameraImage image,
    required CameraDescription camera,
  }) {
    if (image.planes.isEmpty) {
      return null;
    }

    final rotation = InputImageRotationValue.fromRawValue(
      camera.sensorOrientation,
    );
    final format = InputImageFormatValue.fromRawValue(image.format.raw);

    if (rotation == null || format == null) {
      return null;
    }

    final bytes = _concatenatePlanes(image.planes);
    final metadata = InputImageMetadata(
      size: Size(image.width.toDouble(), image.height.toDouble()),
      rotation: rotation,
      format: format,
      bytesPerRow: image.planes.first.bytesPerRow,
    );

    return InputImage.fromBytes(bytes: bytes, metadata: metadata);
  }

  Uint8List _concatenatePlanes(List<Plane> planes) {
    final writeBuffer = BytesBuilder(copy: false);
    for (final plane in planes) {
      writeBuffer.add(plane.bytes);
    }
    return writeBuffer.toBytes();
  }
}
