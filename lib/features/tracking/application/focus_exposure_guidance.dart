class FocusExposureGuidance {
  const FocusExposureGuidance({
    required this.focusStatus,
    required this.exposureStatus,
    required this.calibrationStatus,
    required this.operatorMessage,
    this.averageBrightness,
    this.averageSharpness,
  });

  final String focusStatus;
  final String exposureStatus;
  final String calibrationStatus;
  final String operatorMessage;
  final double? averageBrightness;
  final double? averageSharpness;
}
