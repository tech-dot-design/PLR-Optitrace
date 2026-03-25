class CaptureCalibrationSnapshot {
  const CaptureCalibrationSnapshot({
    required this.focusMode,
    required this.exposureMode,
    required this.focusPointSupported,
    required this.exposurePointSupported,
    required this.centerFocusPointApplied,
    required this.centerExposurePointApplied,
    this.minExposureOffset,
    this.maxExposureOffset,
    this.exposureOffsetStepSize,
    this.appliedExposureOffset,
  });

  final String focusMode;
  final String exposureMode;
  final bool focusPointSupported;
  final bool exposurePointSupported;
  final bool centerFocusPointApplied;
  final bool centerExposurePointApplied;
  final double? minExposureOffset;
  final double? maxExposureOffset;
  final double? exposureOffsetStepSize;
  final double? appliedExposureOffset;

  String get calibrationStatus {
    if (centerFocusPointApplied && centerExposurePointApplied) {
      return 'Centered auto';
    }

    if (centerFocusPointApplied || centerExposurePointApplied) {
      return 'Partial center weighting';
    }

    return 'Auto modes only';
  }

  String toNoteSummary() {
    final exposureRange = minExposureOffset == null || maxExposureOffset == null
        ? 'n/a'
        : '${minExposureOffset!.toStringAsFixed(1)}..${maxExposureOffset!.toStringAsFixed(1)} EV';
    final appliedOffset = appliedExposureOffset == null
        ? 'n/a'
        : '${appliedExposureOffset!.toStringAsFixed(1)} EV';

    return 'focus=$focusMode exposure=$exposureMode calibration=$calibrationStatus exposure_range=$exposureRange applied_exposure=$appliedOffset';
  }
}
