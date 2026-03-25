import 'dart:math';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:optitrace/features/tracking/application/camera_image_luminance_reader.dart';
import 'package:optitrace/features/tracking/application/frame_diagnostics.dart';

class FrameDiagnosticsExtractor {
  const FrameDiagnosticsExtractor({
    CameraImageLuminanceReader luminanceReader =
        const CameraImageLuminanceReader(),
  }) : _luminanceReader = luminanceReader;

  final CameraImageLuminanceReader _luminanceReader;

  FrameDiagnostics? extract({
    required CameraImage image,
    required Rect region,
  }) {
    final startX = max(0, region.left.floor());
    final endX = min(image.width - 1, region.right.ceil());
    final startY = max(0, region.top.floor());
    final endY = min(image.height - 1, region.bottom.ceil());

    if (endX <= startX || endY <= startY) {
      return null;
    }

    const sampleStep = 4;
    final rowBrightness = <double>[];
    var brightnessSum = 0.0;
    var brightnessCount = 0;
    var sharpnessSum = 0.0;
    var sharpnessCount = 0;

    for (var y = startY; y <= endY; y += sampleStep) {
      double? previousLuma;
      for (var x = startX; x <= endX; x += sampleStep) {
        final luminance = _luminanceReader.luminanceAt(image, x, y);
        if (luminance == null) {
          continue;
        }

        brightnessSum += luminance;
        brightnessCount += 1;

        if (previousLuma != null) {
          sharpnessSum += (luminance - previousLuma).abs();
          sharpnessCount += 1;
        }
        previousLuma = luminance;
        rowBrightness.add(luminance);
      }
    }

    if (brightnessCount == 0) {
      return null;
    }

    return FrameDiagnostics(
      faceBrightnessScore: brightnessSum / brightnessCount,
      focusSharpnessScore: sharpnessCount == 0 ? 0 : sharpnessSum / sharpnessCount,
    );
  }

  FrameDiagnostics? extractWholeFrame({required CameraImage image}) {
    return extract(
      image: image,
      region: Rect.fromLTWH(
        0,
        0,
        image.width.toDouble(),
        image.height.toDouble(),
      ),
    );
  }
}
