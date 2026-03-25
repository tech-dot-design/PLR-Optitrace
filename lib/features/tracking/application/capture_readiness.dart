class CaptureReadiness {
  const CaptureReadiness({
    required this.isReady,
    required this.stableSampleCount,
    required this.message,
  });

  final bool isReady;
  final int stableSampleCount;
  final String message;
}
