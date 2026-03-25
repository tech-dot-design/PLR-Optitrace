class ScanSession {
  const ScanSession({
    this.id,
    required this.startedAt,
    required this.completedAt,
    required this.cameraName,
    required this.lensDirection,
    required this.stimulusMode,
    required this.countdownMs,
    required this.stimulusStartOffsetMs,
    required this.stimulusDurationMs,
    required this.recoveryDurationMs,
    required this.totalDurationMs,
    required this.previewReady,
    required this.status,
    required this.notes,
  });

  final int? id;
  final DateTime startedAt;
  final DateTime completedAt;
  final String cameraName;
  final String lensDirection;
  final String stimulusMode;
  final int countdownMs;
  final int stimulusStartOffsetMs;
  final int stimulusDurationMs;
  final int recoveryDurationMs;
  final int totalDurationMs;
  final bool previewReady;
  final String status;
  final String notes;

  ScanSession copyWith({int? id}) {
    return ScanSession(
      id: id ?? this.id,
      startedAt: startedAt,
      completedAt: completedAt,
      cameraName: cameraName,
      lensDirection: lensDirection,
      stimulusMode: stimulusMode,
      countdownMs: countdownMs,
      stimulusStartOffsetMs: stimulusStartOffsetMs,
      stimulusDurationMs: stimulusDurationMs,
      recoveryDurationMs: recoveryDurationMs,
      totalDurationMs: totalDurationMs,
      previewReady: previewReady,
      status: status,
      notes: notes,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'started_at': startedAt.toIso8601String(),
      'completed_at': completedAt.toIso8601String(),
      'camera_name': cameraName,
      'lens_direction': lensDirection,
      'stimulus_mode': stimulusMode,
      'countdown_ms': countdownMs,
      'stimulus_start_offset_ms': stimulusStartOffsetMs,
      'stimulus_duration_ms': stimulusDurationMs,
      'recovery_duration_ms': recoveryDurationMs,
      'total_duration_ms': totalDurationMs,
      'preview_ready': previewReady ? 1 : 0,
      'status': status,
      'notes': notes,
    };
  }

  factory ScanSession.fromMap(Map<String, Object?> map) {
    return ScanSession(
      id: map['id'] as int?,
      startedAt: DateTime.parse(map['started_at'] as String),
      completedAt: DateTime.parse(map['completed_at'] as String),
      cameraName: map['camera_name'] as String,
      lensDirection: map['lens_direction'] as String,
      stimulusMode: map['stimulus_mode'] as String,
      countdownMs: map['countdown_ms'] as int,
      stimulusStartOffsetMs: map['stimulus_start_offset_ms'] as int,
      stimulusDurationMs: map['stimulus_duration_ms'] as int,
      recoveryDurationMs: map['recovery_duration_ms'] as int,
      totalDurationMs: map['total_duration_ms'] as int,
      previewReady: (map['preview_ready'] as int) == 1,
      status: map['status'] as String,
      notes: map['notes'] as String,
    );
  }
}
