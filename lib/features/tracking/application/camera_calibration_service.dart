import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';
import 'package:optitrace/features/tracking/application/capture_calibration_snapshot.dart';

class CameraCalibrationService {
  const CameraCalibrationService();

  Future<CaptureCalibrationSnapshot> apply(CameraController controller) async {
    var focusMode = controller.value.focusMode;
    var exposureMode = controller.value.exposureMode;
    final focusPointSupported = controller.value.focusPointSupported;
    final exposurePointSupported = controller.value.exposurePointSupported;
    var centerFocusPointApplied = false;
    var centerExposurePointApplied = false;
    double? minExposureOffset;
    double? maxExposureOffset;
    double? exposureOffsetStepSize;
    double? appliedExposureOffset;

    try {
      await controller.setFocusMode(FocusMode.auto);
      focusMode = controller.value.focusMode;
    } on CameraException {
      // Keep initialization resilient on devices with limited focus controls.
    }

    try {
      await controller.setExposureMode(ExposureMode.auto);
      exposureMode = controller.value.exposureMode;
    } on CameraException {
      // Keep initialization resilient on devices with limited exposure controls.
    }

    if (focusPointSupported) {
      try {
        await controller.setFocusPoint(const Offset(0.5, 0.5));
        centerFocusPointApplied = true;
      } on CameraException {
        // Ignore devices that expose support flags but still reject focus points.
      }
    }

    if (exposurePointSupported) {
      try {
        await controller.setExposurePoint(const Offset(0.5, 0.5));
        centerExposurePointApplied = true;
      } on CameraException {
        // Ignore devices that expose support flags but still reject exposure points.
      }
    }

    try {
      minExposureOffset = await controller.getMinExposureOffset();
      maxExposureOffset = await controller.getMaxExposureOffset();
      exposureOffsetStepSize = await controller.getExposureOffsetStepSize();
      final preferredOffset = _preferredExposureOffset(
        minExposureOffset,
        maxExposureOffset,
      );
      appliedExposureOffset = await controller.setExposureOffset(preferredOffset);
    } on CameraException {
      // Some devices support auto exposure but not manual offset control.
    }

    return CaptureCalibrationSnapshot(
      focusMode: focusMode.name,
      exposureMode: exposureMode.name,
      focusPointSupported: focusPointSupported,
      exposurePointSupported: exposurePointSupported,
      centerFocusPointApplied: centerFocusPointApplied,
      centerExposurePointApplied: centerExposurePointApplied,
      minExposureOffset: minExposureOffset,
      maxExposureOffset: maxExposureOffset,
      exposureOffsetStepSize: exposureOffsetStepSize,
      appliedExposureOffset: appliedExposureOffset,
    );
  }

  double _preferredExposureOffset(double minOffset, double maxOffset) {
    if (minOffset <= 0 && maxOffset >= 0) {
      return 0;
    }

    return (minOffset + maxOffset) / 2;
  }
}
