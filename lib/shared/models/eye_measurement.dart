class EyeMeasurement {
  const EyeMeasurement({
    this.id,
    this.scanSessionId,
    required this.capturedAtOffsetMs,
    required this.faceDetected,
    this.stimulusActive,
    this.torchActive,
    this.trackingId,
    this.leftEyeX,
    this.leftEyeY,
    this.rightEyeX,
    this.rightEyeY,
    this.eyeSpanPx,
    this.leftEyeRoiX,
    this.leftEyeRoiY,
    this.leftEyeRoiWidth,
    this.leftEyeRoiHeight,
    this.rightEyeRoiX,
    this.rightEyeRoiY,
    this.rightEyeRoiWidth,
    this.rightEyeRoiHeight,
    this.leftPupilX,
    this.leftPupilY,
    this.rightPupilX,
    this.rightPupilY,
    this.leftPupilDiameterPx,
    this.rightPupilDiameterPx,
    this.pupilDiameterPx,
    this.leftPupilConfidence,
    this.rightPupilConfidence,
    this.pupilConfidence,
    this.faceWidthPx,
    this.faceHeightPx,
    this.faceBrightnessScore,
    this.focusSharpnessScore,
    this.leftEyeOpenProbability,
    this.rightEyeOpenProbability,
    required this.source,
  });

  final int? id;
  final int? scanSessionId;
  final int capturedAtOffsetMs;
  final bool faceDetected;
  final bool? stimulusActive;
  final bool? torchActive;
  final int? trackingId;
  final double? leftEyeX;
  final double? leftEyeY;
  final double? rightEyeX;
  final double? rightEyeY;
  final double? eyeSpanPx;
  final double? leftEyeRoiX;
  final double? leftEyeRoiY;
  final double? leftEyeRoiWidth;
  final double? leftEyeRoiHeight;
  final double? rightEyeRoiX;
  final double? rightEyeRoiY;
  final double? rightEyeRoiWidth;
  final double? rightEyeRoiHeight;
  final double? leftPupilX;
  final double? leftPupilY;
  final double? rightPupilX;
  final double? rightPupilY;
  final double? leftPupilDiameterPx;
  final double? rightPupilDiameterPx;
  final double? pupilDiameterPx;
  final double? leftPupilConfidence;
  final double? rightPupilConfidence;
  final double? pupilConfidence;
  final double? faceWidthPx;
  final double? faceHeightPx;
  final double? faceBrightnessScore;
  final double? focusSharpnessScore;
  final double? leftEyeOpenProbability;
  final double? rightEyeOpenProbability;
  final String source;

  EyeMeasurement copyWith({int? id, int? scanSessionId}) {
    return EyeMeasurement(
      id: id ?? this.id,
      scanSessionId: scanSessionId ?? this.scanSessionId,
      capturedAtOffsetMs: capturedAtOffsetMs,
      faceDetected: faceDetected,
      stimulusActive: stimulusActive,
      torchActive: torchActive,
      trackingId: trackingId,
      leftEyeX: leftEyeX,
      leftEyeY: leftEyeY,
      rightEyeX: rightEyeX,
      rightEyeY: rightEyeY,
      eyeSpanPx: eyeSpanPx,
      leftEyeRoiX: leftEyeRoiX,
      leftEyeRoiY: leftEyeRoiY,
      leftEyeRoiWidth: leftEyeRoiWidth,
      leftEyeRoiHeight: leftEyeRoiHeight,
      rightEyeRoiX: rightEyeRoiX,
      rightEyeRoiY: rightEyeRoiY,
      rightEyeRoiWidth: rightEyeRoiWidth,
      rightEyeRoiHeight: rightEyeRoiHeight,
      leftPupilX: leftPupilX,
      leftPupilY: leftPupilY,
      rightPupilX: rightPupilX,
      rightPupilY: rightPupilY,
      leftPupilDiameterPx: leftPupilDiameterPx,
      rightPupilDiameterPx: rightPupilDiameterPx,
      pupilDiameterPx: pupilDiameterPx,
      leftPupilConfidence: leftPupilConfidence,
      rightPupilConfidence: rightPupilConfidence,
      pupilConfidence: pupilConfidence,
      faceWidthPx: faceWidthPx,
      faceHeightPx: faceHeightPx,
      faceBrightnessScore: faceBrightnessScore,
      focusSharpnessScore: focusSharpnessScore,
      leftEyeOpenProbability: leftEyeOpenProbability,
      rightEyeOpenProbability: rightEyeOpenProbability,
      source: source,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'scan_session_id': scanSessionId,
      'captured_at_offset_ms': capturedAtOffsetMs,
      'face_detected': faceDetected ? 1 : 0,
      'stimulus_active': stimulusActive == null
          ? null
          : (stimulusActive! ? 1 : 0),
      'torch_active': torchActive == null ? null : (torchActive! ? 1 : 0),
      'tracking_id': trackingId,
      'left_eye_x': leftEyeX,
      'left_eye_y': leftEyeY,
      'right_eye_x': rightEyeX,
      'right_eye_y': rightEyeY,
      'eye_span_px': eyeSpanPx,
      'left_eye_roi_x': leftEyeRoiX,
      'left_eye_roi_y': leftEyeRoiY,
      'left_eye_roi_width': leftEyeRoiWidth,
      'left_eye_roi_height': leftEyeRoiHeight,
      'right_eye_roi_x': rightEyeRoiX,
      'right_eye_roi_y': rightEyeRoiY,
      'right_eye_roi_width': rightEyeRoiWidth,
      'right_eye_roi_height': rightEyeRoiHeight,
      'left_pupil_x': leftPupilX,
      'left_pupil_y': leftPupilY,
      'right_pupil_x': rightPupilX,
      'right_pupil_y': rightPupilY,
      'left_pupil_diameter_px': leftPupilDiameterPx,
      'right_pupil_diameter_px': rightPupilDiameterPx,
      'pupil_diameter_px': pupilDiameterPx,
      'left_pupil_confidence': leftPupilConfidence,
      'right_pupil_confidence': rightPupilConfidence,
      'pupil_confidence': pupilConfidence,
      'face_width_px': faceWidthPx,
      'face_height_px': faceHeightPx,
      'face_brightness_score': faceBrightnessScore,
      'focus_sharpness_score': focusSharpnessScore,
      'left_eye_open_probability': leftEyeOpenProbability,
      'right_eye_open_probability': rightEyeOpenProbability,
      'source': source,
    };
  }

  factory EyeMeasurement.fromMap(Map<String, Object?> map) {
    return EyeMeasurement(
      id: map['id'] as int?,
      scanSessionId: map['scan_session_id'] as int?,
      capturedAtOffsetMs: map['captured_at_offset_ms'] as int,
      faceDetected: (map['face_detected'] as int) == 1,
      stimulusActive: switch (map['stimulus_active']) {
        final int value => value == 1,
        _ => null,
      },
      torchActive: switch (map['torch_active']) {
        final int value => value == 1,
        _ => null,
      },
      trackingId: map['tracking_id'] as int?,
      leftEyeX: map['left_eye_x'] as double?,
      leftEyeY: map['left_eye_y'] as double?,
      rightEyeX: map['right_eye_x'] as double?,
      rightEyeY: map['right_eye_y'] as double?,
      eyeSpanPx: map['eye_span_px'] as double?,
      leftEyeRoiX: map['left_eye_roi_x'] as double?,
      leftEyeRoiY: map['left_eye_roi_y'] as double?,
      leftEyeRoiWidth: map['left_eye_roi_width'] as double?,
      leftEyeRoiHeight: map['left_eye_roi_height'] as double?,
      rightEyeRoiX: map['right_eye_roi_x'] as double?,
      rightEyeRoiY: map['right_eye_roi_y'] as double?,
      rightEyeRoiWidth: map['right_eye_roi_width'] as double?,
      rightEyeRoiHeight: map['right_eye_roi_height'] as double?,
      leftPupilX: map['left_pupil_x'] as double?,
      leftPupilY: map['left_pupil_y'] as double?,
      rightPupilX: map['right_pupil_x'] as double?,
      rightPupilY: map['right_pupil_y'] as double?,
      leftPupilDiameterPx: map['left_pupil_diameter_px'] as double?,
      rightPupilDiameterPx: map['right_pupil_diameter_px'] as double?,
      pupilDiameterPx: map['pupil_diameter_px'] as double?,
      leftPupilConfidence: map['left_pupil_confidence'] as double?,
      rightPupilConfidence: map['right_pupil_confidence'] as double?,
      pupilConfidence: map['pupil_confidence'] as double?,
      faceWidthPx: map['face_width_px'] as double?,
      faceHeightPx: map['face_height_px'] as double?,
      faceBrightnessScore: map['face_brightness_score'] as double?,
      focusSharpnessScore: map['focus_sharpness_score'] as double?,
      leftEyeOpenProbability: map['left_eye_open_probability'] as double?,
      rightEyeOpenProbability: map['right_eye_open_probability'] as double?,
      source: map['source'] as String,
    );
  }
}
