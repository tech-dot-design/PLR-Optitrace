class FilteredSignalSample {
  const FilteredSignalSample({
    required this.offsetMs,
    required this.rawPixelValue,
    required this.rawValue,
    required this.rawConfidence,
    required this.filteredValue,
    required this.isRejected,
    required this.rejectionReason,
    required this.normalizationSource,
    required this.selectedEyeLabel,
  });

  final int offsetMs;
  final double? rawPixelValue;
  final double? rawValue;
  final double? rawConfidence;
  final double? filteredValue;
  final bool isRejected;
  final String? rejectionReason;
  final String? normalizationSource;
  final String? selectedEyeLabel;
}
