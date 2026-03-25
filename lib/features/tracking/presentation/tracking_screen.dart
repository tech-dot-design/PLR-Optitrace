import 'dart:async';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:optitrace/features/results/presentation/results_session_screen.dart';
import 'package:optitrace/features/tracking/application/camera_calibration_service.dart';
import 'package:optitrace/features/tracking/application/capture_calibration_snapshot.dart';
import 'package:optitrace/features/startup/application/camera_bootstrap_service.dart';
import 'package:optitrace/features/tracking/application/capture_readiness.dart';
import 'package:optitrace/features/tracking/application/capture_readiness_evaluator.dart';
import 'package:optitrace/features/tracking/application/face_measurement_service.dart';
import 'package:optitrace/features/tracking/application/focus_exposure_guidance.dart';
import 'package:optitrace/features/tracking/application/focus_exposure_guidance_evaluator.dart';
import 'package:optitrace/features/tracking/application/input_image_factory.dart';
import 'package:optitrace/features/tracking/application/scan_protocol.dart';
import 'package:optitrace/features/tracking/application/stimulus_intensity.dart';
import 'package:optitrace/features/tracking/data/scan_capture_repository.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';
import 'package:optitrace/shared/models/scan_session.dart';

enum TrackingWorkflowState {
  idle,
  countdown,
  stimulus,
  recovery,
  saving,
  complete,
}

class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key});

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen>
    with WidgetsBindingObserver {
  static const int _maxPreviewMeasurements = 24;
  static const int _eyeLockMissTolerance = 6;

  final CameraBootstrapService _cameraBootstrapService =
      const CameraBootstrapService();
  final CameraCalibrationService _cameraCalibrationService =
      const CameraCalibrationService();
  final FaceMeasurementService _faceMeasurementService =
      FaceMeasurementService();
  final InputImageFactory _inputImageFactory = const InputImageFactory();
  final ScanCaptureRepository _scanCaptureRepository =
      const ScanCaptureRepository();
  final CaptureReadinessEvaluator _captureReadinessEvaluator =
      const CaptureReadinessEvaluator();
  final FocusExposureGuidanceEvaluator _focusExposureGuidanceEvaluator =
      const FocusExposureGuidanceEvaluator();

  CameraController? _controller;
  CameraDescription? _camera;
  CaptureCalibrationSnapshot? _captureCalibrationSnapshot;
  String? _errorMessage;
  bool _isInitializing = true;
  bool _torchEnabled = false;
  bool _showStimulus = false;
  StimulusIntensity _stimulusIntensity = StimulusIntensity.gentle;
  int _countdownValue = phaseOneScanProtocol.countdownSeconds;
  TrackingWorkflowState _workflowState = TrackingWorkflowState.idle;
  ScanSession? _latestSession;
  EyeMeasurement? _latestMeasurement;
  final List<EyeMeasurement> _bufferedMeasurements = <EyeMeasurement>[];
  Stopwatch? _measurementStopwatch;
  bool _isMeasurementCollectionEnabled = false;
  bool _isDetectorBusy = false;
  bool _isImageStreamRunning = false;
  int _activeScanRunId = 0;
  bool _isStimulusTorchActive = false;
  int? _lockedTrackingId;
  EyeMeasurement? _eyeLockAnchorMeasurement;
  _PreviewOverlayState? _smoothedOverlayState;
  int _trackingMissStreak = 0;
  bool _showDetectionOverlay = true;

  CaptureReadiness get _captureReadiness =>
      _captureReadinessEvaluator.evaluate(_bufferedMeasurements);

  FocusExposureGuidance get _focusExposureGuidance =>
      _focusExposureGuidanceEvaluator.evaluate(
        measurements: _bufferedMeasurements,
        calibrationSnapshot: _captureCalibrationSnapshot,
      );

  String get _subjectLockStatus {
    if (_latestMeasurement?.faceDetected == true &&
        _hasEyeLockGeometry(_latestMeasurement!)) {
      return 'Locked';
    }
    if (_eyeLockAnchorMeasurement != null &&
        _trackingMissStreak > 0 &&
        _trackingMissStreak < _eyeLockMissTolerance) {
      return 'Reacquiring';
    }
    if (_eyeLockAnchorMeasurement != null) {
      return 'Held';
    }
    return 'Searching';
  }

  String? get _liveQualityMessage {
    if (_bufferedMeasurements.isEmpty) {
      return null;
    }

    final recent = _bufferedMeasurements.length > 6
        ? _bufferedMeasurements.sublist(_bufferedMeasurements.length - 6)
        : List<EyeMeasurement>.from(_bufferedMeasurements);
    final validRecent = recent
        .where((m) => m.faceDetected && m.pupilDiameterPx != null)
        .length;
    final blinkLike = recent.where((m) {
      final leftOpen = m.leftEyeOpenProbability ?? 1.0;
      final rightOpen = m.rightEyeOpenProbability ?? 1.0;
      return leftOpen < 0.2 || rightOpen < 0.2;
    }).length;

    final measurement = _latestMeasurement!;
    if (!measurement.faceDetected) {
      if (_eyeLockAnchorMeasurement != null &&
          _trackingMissStreak > 0 &&
          _trackingMissStreak < _eyeLockMissTolerance) {
        return 'Subject lock retained from the last good frame. Reacquiring face geometry now.';
      }
      if (measurement.faceBrightnessScore != null ||
          measurement.focusSharpnessScore != null) {
        return 'Preview active: brightness and focus are updating, but subject tracking has not locked yet.';
      }
      return 'Preview active, but tracking is still warming up.';
    }

    if (measurement.pupilDiameterPx == null) {
      return 'Face found, but the pupil signal is still weak. Hold the eye closer and steadier.';
    }

    if (validRecent < 3) {
      return 'Signal unstable: too few usable samples in the recent window.';
    }

    if (blinkLike >= 2) {
      return 'Repeated blink-like frames detected. Retry likely if this continues.';
    }

    final leftOpen = measurement.leftEyeOpenProbability ?? 1.0;
    final rightOpen = measurement.rightEyeOpenProbability ?? 1.0;
    if (leftOpen < 0.2 || rightOpen < 0.2) {
      return 'Blink likely detected. Hold steady and keep eyes open.';
    }

    return 'Live pupil signal looks usable.';
  }

  bool get _supportsTorch => _camera?.lensDirection == CameraLensDirection.back;

  double get _stimulusOverlayOpacity => _stimulusIntensity.overlayOpacity;

  bool get _canStartGuidedScan =>
      !_isInitializing &&
      _errorMessage == null &&
      _captureReadiness.isReady &&
      _workflowState != TrackingWorkflowState.countdown &&
      _workflowState != TrackingWorkflowState.stimulus &&
      _workflowState != TrackingWorkflowState.recovery &&
      _workflowState != TrackingWorkflowState.saving;

  bool get _canAdjustStimulusIntensity =>
      _workflowState != TrackingWorkflowState.countdown &&
      _workflowState != TrackingWorkflowState.stimulus &&
      _workflowState != TrackingWorkflowState.recovery &&
      _workflowState != TrackingWorkflowState.saving;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _measurementStopwatch?.stop();
    unawaited(_stopImageStream());
    _controller?.dispose();
    unawaited(_faceMeasurementService.close());
    super.dispose();
  }

  @override
  Future<void> didChangeAppLifecycleState(AppLifecycleState state) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    if (state == AppLifecycleState.inactive) {
      if (_isScanRecordingActive) {
        _cancelActiveScan(
          'The scan was interrupted when the app lost focus. Return to the preview and reacquire a stable signal before retrying.',
        );
      }
      await controller.dispose();
      _controller = null;
      return;
    }

    if (state == AppLifecycleState.resumed) {
      await _initializeCamera();
    }
  }

  Future<void> _initializeCamera() async {
    setState(() {
      _isInitializing = true;
      _errorMessage = null;
      _captureCalibrationSnapshot = null;
    });

    final previousController = _controller;
    _controller = null;
    await previousController?.dispose();

    try {
      _camera ??= await _cameraBootstrapService.getPreferredCamera();
    } on CameraException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = _messageForCameraError(error);
        _isInitializing = false;
      });
      return;
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage =
            'Camera setup failed. Check camera permission in Settings and try again.';
        _isInitializing = false;
      });
      return;
    }

    final camera = _camera!;
    final controller = CameraController(
      camera,
      ResolutionPreset.high,
      enableAudio: false,
    );

    try {
      await controller.initialize();
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
      await controller.setFlashMode(FlashMode.off);
      final calibrationSnapshot = await _cameraCalibrationService.apply(
        controller,
      );
      _resetPreviewSampling();
      await _startImageStream(controller);
      if (!mounted) {
        await _stopImageStream();
        await controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _captureCalibrationSnapshot = calibrationSnapshot;
        _torchEnabled = false;
        _isInitializing = false;
      });
    } on CameraException catch (error) {
      await controller.dispose();
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = _messageForCameraError(error);
        _isInitializing = false;
      });
    } catch (_) {
      await controller.dispose();
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage =
            'The tracking preview could not start. Reopen the screen and try again.';
        _isInitializing = false;
      });
    }
  }

  void _resetPreviewSampling() {
    _measurementStopwatch?.stop();
    _measurementStopwatch = Stopwatch()..start();
    _bufferedMeasurements.clear();
    _isMeasurementCollectionEnabled = true;
    _isStimulusTorchActive = false;
    _lockedTrackingId = null;
    _eyeLockAnchorMeasurement = null;
    _smoothedOverlayState = null;
    _trackingMissStreak = 0;
  }

  bool get _isScanRecordingActive =>
      _workflowState == TrackingWorkflowState.countdown ||
      _workflowState == TrackingWorkflowState.stimulus ||
      _workflowState == TrackingWorkflowState.recovery;

  void _cancelActiveScan(String reason) {
    _activeScanRunId += 1;
    _measurementStopwatch?.stop();
    _isMeasurementCollectionEnabled = false;
    _isStimulusTorchActive = false;
    _showStimulus = false;
    _bufferedMeasurements.clear();
    _latestMeasurement = null;
    _lockedTrackingId = null;
    _eyeLockAnchorMeasurement = null;
    _smoothedOverlayState = null;
    _trackingMissStreak = 0;

    if (!mounted) {
      return;
    }

    setState(() {
      _workflowState = TrackingWorkflowState.idle;
      _errorMessage = reason;
    });
  }

  bool _isScanRunCurrent(int runId) => mounted && _activeScanRunId == runId;

  void _storeMeasurement(EyeMeasurement measurement) {
    _bufferedMeasurements.add(measurement);
    if (_isScanRecordingActive) {
      return;
    }

    final overflow = _bufferedMeasurements.length - _maxPreviewMeasurements;
    if (overflow > 0) {
      _bufferedMeasurements.removeRange(0, overflow);
    }
  }

  String _messageForCameraError(CameraException error) {
    switch (error.code) {
      case 'CameraAccessDenied':
        return 'Camera access was denied. Re-enable camera permission in iPhone Settings before starting a scan.';
      case 'CameraAccessDeniedWithoutPrompt':
        return 'Camera access is disabled. Re-enable camera permission in iPhone Settings before starting a scan.';
      case 'CameraAccessRestricted':
        return 'Camera access is not available. Re-enable camera permission in iPhone Settings before starting a scan.';
      case 'AudioAccessDenied':
      case 'AudioAccessDeniedWithoutPrompt':
      case 'AudioAccessRestricted':
        return 'Microphone access blocked camera startup. Re-enable microphone permission in iPhone Settings before starting a scan.';
      case 'NoCameraAvailable':
        return 'No camera was found on this device. OptiTrace needs a working camera to run a scan.';
      default:
        return 'Camera preview failed (${error.code}).';
    }
  }

  Future<void> _toggleTorch() async {
    if (!_supportsTorch) {
      return;
    }

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    final nextTorchState = !_torchEnabled;
    try {
      await controller.setFlashMode(
        nextTorchState ? FlashMode.torch : FlashMode.off,
      );
      if (!mounted) {
        return;
      }

      setState(() {
        _torchEnabled = nextTorchState;
      });
    } on CameraException catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Torch change failed: ${error.code}')),
      );
    }
  }

  Future<void> _runGuidedScan() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        !_canStartGuidedScan) {
      return;
    }

    final selectedStimulusIntensity = _stimulusIntensity;
    final stimulusDuration = phaseOneScanProtocol.stimulusDurationFor(
      selectedStimulusIntensity,
    );
    final runId = ++_activeScanRunId;
    final startTime = DateTime.now();
    final stopwatch = Stopwatch()..start();
    _measurementStopwatch?.stop();
    _measurementStopwatch = Stopwatch()..start();
    _bufferedMeasurements.clear();

    setState(() {
      _workflowState = TrackingWorkflowState.countdown;
      _countdownValue = phaseOneScanProtocol.countdownSeconds;
      _errorMessage = null;
      _latestSession = null;
      _latestMeasurement = null;
    });

    _isMeasurementCollectionEnabled = true;

    for (
      var second = phaseOneScanProtocol.countdownSeconds;
      second >= 1;
      second--
    ) {
      if (!_isScanRunCurrent(runId)) {
        return;
      }

      setState(() {
        _countdownValue = second;
      });

      await Future<void>.delayed(const Duration(seconds: 1));
    }

    if (!_isScanRunCurrent(runId)) {
      return;
    }

    setState(() {
      _workflowState = TrackingWorkflowState.stimulus;
      _showStimulus = true;
    });

    if (_supportsTorch) {
      try {
        await controller.setFlashMode(FlashMode.torch);
        _isStimulusTorchActive = true;
      } on CameraException {
        // Screen stimulus remains the primary sync path.
      }
    }

    final stimulusStartOffsetMs = stopwatch.elapsedMilliseconds;

    await Future<void>.delayed(stimulusDuration);

    if (!_isScanRunCurrent(runId)) {
      return;
    }

    if (_supportsTorch) {
      try {
        await controller.setFlashMode(FlashMode.off);
        _isStimulusTorchActive = false;
      } on CameraException {
        // Keep scan completion resilient even if torch state fails to reset.
      }
    }

    if (!_isScanRunCurrent(runId)) {
      return;
    }

    setState(() {
      _showStimulus = false;
      _workflowState = TrackingWorkflowState.recovery;
    });

    await Future<void>.delayed(phaseOneScanProtocol.recoveryDuration);

    if (!_isScanRunCurrent(runId)) {
      return;
    }

    setState(() {
      _workflowState = TrackingWorkflowState.saving;
    });
    _isMeasurementCollectionEnabled = false;
    _measurementStopwatch?.stop();
    final scanMeasurements = List<EyeMeasurement>.from(_bufferedMeasurements);

    final completedAt = DateTime.now();
    final camera = _camera!;
    final session = ScanSession(
      startedAt: startTime,
      completedAt: completedAt,
      cameraName: camera.name,
      lensDirection: camera.lensDirection.name,
      stimulusMode:
          '${phaseOneScanProtocol.stimulusModeFor(camera)} | ${selectedStimulusIntensity.label}',
      countdownMs: phaseOneScanProtocol.countdownMs,
      stimulusStartOffsetMs: stimulusStartOffsetMs,
      stimulusDurationMs: stimulusDuration.inMilliseconds,
      recoveryDurationMs: phaseOneScanProtocol.recoveryDuration.inMilliseconds,
      totalDurationMs: stopwatch.elapsedMilliseconds,
      previewReady: true,
      status: 'completed',
      notes:
          'Phase 1 guided capture finished with a ${selectedStimulusIntensity.label.toLowerCase()} synchronized stimulus profile and preview alignment overlay. Calibration: ${_captureCalibrationSnapshot?.toNoteSummary() ?? 'not available'}.',
    );

    try {
      final savedSession = await _scanCaptureRepository.save(
        session: session,
        measurements: scanMeasurements,
      );
      if (!_isScanRunCurrent(runId)) {
        return;
      }

      setState(() {
        _latestSession = savedSession;
        _workflowState = TrackingWorkflowState.complete;
      });
    } catch (_) {
      if (!_isScanRunCurrent(runId)) {
        return;
      }

      setState(() {
        _errorMessage =
            'The scan completed, but saving metadata failed. Check storage access and try again.';
        _workflowState = TrackingWorkflowState.idle;
      });
    } finally {
      stopwatch.stop();
      if (mounted && _controller?.value.isInitialized == true) {
        _resetPreviewSampling();
      }
    }
  }

  void _selectStimulusIntensity(StimulusIntensity intensity) {
    if (!_canAdjustStimulusIntensity || _stimulusIntensity == intensity) {
      return;
    }

    setState(() {
      _stimulusIntensity = intensity;
    });
  }

  Future<void> _startImageStream(CameraController controller) async {
    if (_isImageStreamRunning) {
      return;
    }

    await controller.startImageStream((CameraImage image) {
      unawaited(_processCameraImage(image));
    });
    _isImageStreamRunning = true;
  }

  Future<void> _stopImageStream() async {
    final controller = _controller;
    if (controller == null || !_isImageStreamRunning) {
      return;
    }

    try {
      await controller.stopImageStream();
    } on CameraException {
      // Best-effort shutdown.
    } finally {
      _isImageStreamRunning = false;
    }
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (!_isMeasurementCollectionEnabled || _isDetectorBusy) {
      return;
    }

    final measurementStopwatch = _measurementStopwatch;
    if (measurementStopwatch == null || !measurementStopwatch.isRunning) {
      return;
    }

    final inputImage = _inputImageFactory.fromCameraImage(
      image: image,
      camera: _camera!,
    );
    if (inputImage == null) {
      return;
    }

    _isDetectorBusy = true;
    try {
      final measurement = await _faceMeasurementService.measure(
        inputImage: inputImage,
        cameraImage: image,
        capturedAtOffsetMs: measurementStopwatch.elapsedMilliseconds,
        stimulusActive: _workflowState == TrackingWorkflowState.stimulus,
        torchActive: _isStimulusTorchActive || _torchEnabled,
        preferredTrackingId: _lockedTrackingId,
        previousMeasurement: _eyeLockAnchorMeasurement,
      );
      _storeMeasurement(measurement);
      if (!mounted) {
        return;
      }

      final shouldRefreshEyeLockAnchor = _hasEyeLockGeometry(measurement);

      setState(() {
        _latestMeasurement = measurement;
        if (shouldRefreshEyeLockAnchor) {
          _eyeLockAnchorMeasurement = measurement;
          _smoothedOverlayState = _PreviewOverlayState.lerp(
            previous: _smoothedOverlayState,
            next: _PreviewOverlayState.fromMeasurement(measurement),
            factor: 0.38,
          );
          _trackingMissStreak = 0;
        } else {
          _trackingMissStreak += 1;
        }

        if (measurement.faceDetected && measurement.trackingId != null) {
          _lockedTrackingId = measurement.trackingId;
        } else if (_trackingMissStreak >= _eyeLockMissTolerance) {
          _lockedTrackingId = null;
          _eyeLockAnchorMeasurement = null;
          _smoothedOverlayState = null;
        }
      });
    } catch (_) {
      // Keep the scan flow resilient; missing a frame is acceptable here.
    } finally {
      _isDetectorBusy = false;
    }
  }

  Future<void> _openLatestResults() async {
    final session = _latestSession;
    if (session == null || session.id == null) {
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ResultsSessionScreen(session: session),
      ),
    );
  }

  void _toggleDetectionOverlay() {
    setState(() {
      _showDetectionOverlay = !_showDetectionOverlay;
    });
  }

  bool _hasEyeLockGeometry(EyeMeasurement measurement) {
    if (!measurement.faceDetected) {
      return false;
    }

    final hasEyeCenters =
        (measurement.leftEyeX != null && measurement.leftEyeY != null) ||
        (measurement.rightEyeX != null && measurement.rightEyeY != null);
    final hasEyeRoi =
        (measurement.leftEyeRoiX != null &&
            measurement.leftEyeRoiY != null &&
            measurement.leftEyeRoiWidth != null &&
            measurement.leftEyeRoiHeight != null) ||
        (measurement.rightEyeRoiX != null &&
            measurement.rightEyeRoiY != null &&
            measurement.rightEyeRoiWidth != null &&
            measurement.rightEyeRoiHeight != null);

    return hasEyeCenters || hasEyeRoi;
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tracking Preview'),
        actions: [
          IconButton(
            onPressed: controller != null ? _toggleDetectionOverlay : null,
            icon: Icon(
              _showDetectionOverlay ? Icons.visibility : Icons.visibility_off,
            ),
            tooltip: _showDetectionOverlay
                ? 'Hide live detection'
                : 'Show live detection',
          ),
          IconButton(
            onPressed: _supportsTorch && controller != null
                ? _toggleTorch
                : null,
            icon: Icon(_torchEnabled ? Icons.flash_on : Icons.flash_off),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Expanded(
                    flex: 5,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: ColoredBox(
                        color: const Color(0xFF0B1120),
                        child: _buildPreview(controller),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    flex: 4,
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: _TrackingStatusPanel(
                        isInitializing: _isInitializing,
                        errorMessage: _errorMessage,
                        workflowState: _workflowState,
                        lensDirection: _camera?.lensDirection.name ?? 'pending',
                        supportsTorch: _supportsTorch,
                        isTorchEnabled: _torchEnabled,
                        selectedStimulusIntensity: _stimulusIntensity,
                        canAdjustStimulusIntensity: _canAdjustStimulusIntensity,
                        countdownValue: _countdownValue,
                        latestSession: _latestSession,
                        latestMeasurement: _latestMeasurement,
                        measurementCount: _bufferedMeasurements.length,
                        subjectLockStatus: _subjectLockStatus,
                        liveQualityMessage: _liveQualityMessage,
                        focusExposureGuidance: _focusExposureGuidance,
                        calibrationSnapshot: _captureCalibrationSnapshot,
                        readinessMessage: _captureReadiness.message,
                        readinessStableSamples:
                            _captureReadiness.stableSampleCount,
                        isReadyToStart: _captureReadiness.isReady,
                        onRetry: _initializeCamera,
                        onStimulusIntensityChanged: _selectStimulusIntensity,
                        onStartGuidedScan: _runGuidedScan,
                        onViewResults: _latestSession?.id == null
                            ? null
                            : _openLatestResults,
                        canStartGuidedScan: _canStartGuidedScan,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPreview(CameraController? controller) {
    if (_isInitializing) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null && controller == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
        ),
      );
    }

    if (controller == null || !controller.value.isInitialized) {
      return const Center(
        child: Text(
          'Camera preview unavailable.',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: controller.value.previewSize!.height,
            height: controller.value.previewSize!.width,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CameraPreview(controller),
                if (_showDetectionOverlay)
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _PupilDetectionPainter(
                        overlayState: _smoothedOverlayState,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0x804CC9F0), width: 2),
            ),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: _showStimulus ? 220 : 180,
                height: _showStimulus ? 220 : 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _showStimulus
                      ? Colors.white.withValues(
                          alpha: (_stimulusOverlayOpacity * 0.4).clamp(
                            0.12,
                            0.32,
                          ),
                        )
                      : Colors.transparent,
                  border: Border.all(
                    color: _showStimulus
                        ? Colors.white
                        : const Color(0xFF4CC9F0),
                    width: 3,
                  ),
                ),
                child: Center(
                  child: Text(
                    _overlayLabel(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _showStimulus ? Colors.black : Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize:
                          _workflowState == TrackingWorkflowState.countdown
                          ? 42
                          : 16,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: Align(
            alignment: Alignment.topLeft,
            child: Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x334CC9F0)),
              ),
              child: Text(
                'Tracking preview\nState: ${_workflowState.name}\nFace: ${_latestMeasurement?.faceDetected == true ? 'yes' : 'no'}\nLock: $_subjectLockStatus\nOverlay: ${_showDetectionOverlay ? 'on' : 'off'}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 100),
            opacity: _showStimulus ? _stimulusOverlayOpacity : 0,
            child: const ColoredBox(color: Colors.white),
          ),
        ),
      ],
    );
  }

  String _overlayLabel() {
    switch (_workflowState) {
      case TrackingWorkflowState.countdown:
        return '$_countdownValue';
      case TrackingWorkflowState.stimulus:
        return 'Light\nStimulus';
      case TrackingWorkflowState.recovery:
        return 'Recovery';
      case TrackingWorkflowState.saving:
        return 'Saving';
      case TrackingWorkflowState.complete:
        return 'Saved';
      case TrackingWorkflowState.idle:
        return 'Align one eye here';
    }
  }
}

class _TrackingStatusPanel extends StatelessWidget {
  const _TrackingStatusPanel({
    required this.isInitializing,
    required this.errorMessage,
    required this.workflowState,
    required this.lensDirection,
    required this.supportsTorch,
    required this.isTorchEnabled,
    required this.selectedStimulusIntensity,
    required this.canAdjustStimulusIntensity,
    required this.countdownValue,
    required this.latestSession,
    required this.latestMeasurement,
    required this.measurementCount,
    required this.subjectLockStatus,
    required this.liveQualityMessage,
    required this.focusExposureGuidance,
    required this.calibrationSnapshot,
    required this.readinessMessage,
    required this.readinessStableSamples,
    required this.isReadyToStart,
    required this.onRetry,
    required this.onStimulusIntensityChanged,
    required this.onStartGuidedScan,
    required this.onViewResults,
    required this.canStartGuidedScan,
  });

  final bool isInitializing;
  final String? errorMessage;
  final TrackingWorkflowState workflowState;
  final String lensDirection;
  final bool supportsTorch;
  final bool isTorchEnabled;
  final StimulusIntensity selectedStimulusIntensity;
  final bool canAdjustStimulusIntensity;
  final int countdownValue;
  final ScanSession? latestSession;
  final EyeMeasurement? latestMeasurement;
  final int measurementCount;
  final String subjectLockStatus;
  final String? liveQualityMessage;
  final FocusExposureGuidance focusExposureGuidance;
  final CaptureCalibrationSnapshot? calibrationSnapshot;
  final String readinessMessage;
  final int readinessStableSamples;
  final bool isReadyToStart;
  final VoidCallback onRetry;
  final ValueChanged<StimulusIntensity> onStimulusIntensityChanged;
  final VoidCallback onStartGuidedScan;
  final Future<void> Function()? onViewResults;
  final bool canStartGuidedScan;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              errorMessage == null ? 'Phase 1 Guided Scan' : 'Tracking Blocked',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              _buildMessage(),
              style: const TextStyle(color: Colors.white70, height: 1.4),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _InfoChip(label: 'Lens', value: lensDirection),
                _InfoChip(
                  label: 'Stimulus',
                  value: supportsTorch ? 'Screen + torch' : 'Screen',
                ),
                _InfoChip(
                  label: 'Intensity',
                  value: selectedStimulusIntensity.label,
                ),
                _InfoChip(
                  label: 'Torch',
                  value: supportsTorch
                      ? isTorchEnabled
                            ? 'Enabled'
                            : 'Off'
                      : 'N/A',
                ),
                _InfoChip(label: 'State', value: _workflowLabel()),
                _InfoChip(label: 'Lock', value: subjectLockStatus),
                _InfoChip(label: 'Samples', value: '$measurementCount'),
              ],
            ),
            const SizedBox(height: 14),
            if (latestMeasurement != null)
              _MeasurementSummary(measurement: latestMeasurement!),
            if (calibrationSnapshot != null)
              _CalibrationSummary(snapshot: calibrationSnapshot!),
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isReadyToStart
                    ? const Color(0xFF163127)
                    : const Color(0xFF1F2937),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isReadyToStart
                      ? const Color(0x664ADE80)
                      : const Color(0x334CC9F0),
                ),
              ),
              child: Text(
                'Readiness: $readinessMessage ($readinessStableSamples stable samples)',
                style: const TextStyle(color: Colors.white70, height: 1.4),
              ),
            ),
            if (liveQualityMessage != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F2937),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0x334CC9F0)),
                ),
                child: Text(
                  liveQualityMessage!,
                  style: const TextStyle(color: Colors.white70, height: 1.4),
                ),
              ),
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF111827),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0x334CC9F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Stimulus Intensity',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final intensity in StimulusIntensity.values)
                        ChoiceChip(
                          label: Text(intensity.label),
                          selected: selectedStimulusIntensity == intensity,
                          onSelected: canAdjustStimulusIntensity
                              ? (_) => onStimulusIntensityChanged(intensity)
                              : null,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    selectedStimulusIntensity.description,
                    style: const TextStyle(color: Colors.white70, height: 1.4),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Current stimulus duration: ${selectedStimulusIntensity.stimulusDuration.inMilliseconds} ms',
                    style: const TextStyle(color: Colors.white70, height: 1.4),
                  ),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF111827),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0x334CC9F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Focus + Exposure Guidance',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Focus: ${focusExposureGuidance.focusStatus} | Exposure: ${focusExposureGuidance.exposureStatus} | Calibration: ${focusExposureGuidance.calibrationStatus}',
                    style: const TextStyle(color: Colors.white70, height: 1.4),
                  ),
                  if (focusExposureGuidance.averageBrightness != null ||
                      focusExposureGuidance.averageSharpness != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Brightness: ${_formatMetric(focusExposureGuidance.averageBrightness)} | Sharpness: ${_formatMetric(focusExposureGuidance.averageSharpness)}',
                      style: const TextStyle(
                        color: Colors.white70,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    focusExposureGuidance.operatorMessage,
                    style: const TextStyle(color: Colors.white70, height: 1.4),
                  ),
                ],
              ),
            ),
            if (latestSession != null) _SessionSummary(session: latestSession!),
            if (errorMessage != null) ...[
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry Preview'),
              ),
            ] else ...[
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: canStartGuidedScan ? onStartGuidedScan : null,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(
                    latestSession == null
                        ? 'Run Guided Scan'
                        : 'Retry Guided Scan',
                  ),
                ),
              ),
              if (latestSession != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: onViewResults,
                    icon: const Icon(Icons.insights),
                    label: const Text('View Results'),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  String _workflowLabel() {
    switch (workflowState) {
      case TrackingWorkflowState.idle:
        return 'Ready';
      case TrackingWorkflowState.countdown:
        return 'Countdown $countdownValue';
      case TrackingWorkflowState.stimulus:
        return 'Stimulus';
      case TrackingWorkflowState.recovery:
        return 'Recovery';
      case TrackingWorkflowState.saving:
        return 'Saving';
      case TrackingWorkflowState.complete:
        return 'Saved';
    }
  }

  String _formatMetric(double? value) {
    if (value == null) {
      return 'n/a';
    }
    return value.toStringAsFixed(1);
  }

  String _buildMessage() {
    if (errorMessage != null) {
      return errorMessage!;
    }

    if (isInitializing) {
      return 'Starting the camera preview and locking portrait capture orientation.';
    }

    switch (workflowState) {
      case TrackingWorkflowState.idle:
        return 'Preview ready. Choose a stimulus intensity, then run the 3-second guided scan. The back camera uses a synchronized torch stimulus, followed by a short recovery window and local metadata save.';
      case TrackingWorkflowState.countdown:
        return 'Hold the phone steady and keep one eye centered. The ${selectedStimulusIntensity.label.toLowerCase()} scan starts in $countdownValue.';
      case TrackingWorkflowState.stimulus:
        return 'Stimulus active at ${selectedStimulusIntensity.label.toLowerCase()} intensity. Keep the subject steady while the light event is applied.';
      case TrackingWorkflowState.recovery:
        return 'Recovery window in progress. Maintain alignment while the scan timing completes.';
      case TrackingWorkflowState.saving:
        return 'Saving scan metadata to the local database.';
      case TrackingWorkflowState.complete:
        return 'Guided capture completed and saved locally. Results are ready to review for the latest session.';
    }
  }
}

class _MeasurementSummary extends StatelessWidget {
  const _MeasurementSummary({required this.measurement});

  final EyeMeasurement measurement;

  @override
  Widget build(BuildContext context) {
    final faceStatus = measurement.faceDetected ? 'Detected' : 'Missing';
    final pupilDiameter = measurement.pupilDiameterPx == null
        ? 'n/a'
        : measurement.pupilDiameterPx!.toStringAsFixed(1);
    final brightness = measurement.faceBrightnessScore == null
        ? 'n/a'
        : measurement.faceBrightnessScore!.toStringAsFixed(1);
    final sharpness = measurement.focusSharpnessScore == null
        ? 'n/a'
        : measurement.focusSharpnessScore!.toStringAsFixed(1);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x3322C55E)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Latest Measurement',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Face: $faceStatus | Offset: ${measurement.capturedAtOffsetMs} ms',
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 6),
          Text(
            'Pupil proxy: $pupilDiameter px | Left open: ${_formatProbability(measurement.leftEyeOpenProbability)} | Right open: ${_formatProbability(measurement.rightEyeOpenProbability)}',
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
          const SizedBox(height: 6),
          Text(
            'Pupil confidence: ${_formatConfidence(measurement.pupilConfidence)}',
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
          const SizedBox(height: 6),
          Text(
            'Brightness: $brightness | Sharpness: $sharpness',
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
        ],
      ),
    );
  }

  String _formatProbability(double? value) {
    if (value == null) {
      return 'n/a';
    }
    return value.toStringAsFixed(2);
  }

  String _formatConfidence(double? value) {
    if (value == null) {
      return 'n/a';
    }
    return '${(value * 100).toStringAsFixed(0)}%';
  }
}

class _CalibrationSummary extends StatelessWidget {
  const _CalibrationSummary({required this.snapshot});

  final CaptureCalibrationSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final exposureRange =
        snapshot.minExposureOffset == null || snapshot.maxExposureOffset == null
        ? 'n/a'
        : '${snapshot.minExposureOffset!.toStringAsFixed(1)}..${snapshot.maxExposureOffset!.toStringAsFixed(1)} EV';
    final appliedExposure = snapshot.appliedExposureOffset == null
        ? 'n/a'
        : '${snapshot.appliedExposureOffset!.toStringAsFixed(1)} EV';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x3322C55E)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Calibration Hook',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Focus: ${snapshot.focusMode} | Exposure: ${snapshot.exposureMode} | ${snapshot.calibrationStatus}',
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
          const SizedBox(height: 6),
          Text(
            'Focus point supported: ${snapshot.focusPointSupported ? 'yes' : 'no'} | Exposure point supported: ${snapshot.exposurePointSupported ? 'yes' : 'no'}',
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
          const SizedBox(height: 6),
          Text(
            'Exposure range: $exposureRange | Applied: $appliedExposure',
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _SessionSummary extends StatelessWidget {
  const _SessionSummary({required this.session});

  final ScanSession session;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM d, HH:mm:ss');
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x334CC9F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Latest Saved Session',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Started ${dateFormat.format(session.startedAt)}',
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 6),
          Text(
            'Stimulus: ${session.stimulusMode} | Total: ${session.totalDurationMs} ms',
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 6),
          Text(
            'Stimulus offset: ${session.stimulusStartOffsetMs} ms | Stimulus duration: ${session.stimulusDurationMs} ms',
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x3338BDF8)),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _PupilDetectionPainter extends CustomPainter {
  const _PupilDetectionPainter({required this.overlayState});

  final _PreviewOverlayState? overlayState;

  @override
  void paint(Canvas canvas, Size size) {
    final overlayState = this.overlayState;
    if (overlayState == null) {
      return;
    }

    _paintEye(
      canvas: canvas,
      size: size,
      eye: overlayState.leftEye,
      color: const Color(0xFF4CC9F0),
      label: 'L',
    );
    _paintEye(
      canvas: canvas,
      size: size,
      eye: overlayState.rightEye,
      color: const Color(0xFF22C55E),
      label: 'R',
    );
  }

  void _paintEye({
    required Canvas canvas,
    required Size size,
    required _PreviewEyeOverlayState? eye,
    required Color color,
    required String label,
  }) {
    if (eye == null) {
      return;
    }

    final roiX = eye.roiX;
    final roiY = eye.roiY;
    final roiWidth = eye.roiWidth;
    final roiHeight = eye.roiHeight;
    if (roiX == null || roiY == null || roiWidth == null || roiHeight == null) {
      return;
    }

    final rect = Rect.fromLTWH(roiX, roiY, roiWidth, roiHeight);
    final borderPaint = Paint()
      ..color = color.withValues(alpha: 0.95)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final fillPaint = Paint()
      ..color = color.withValues(
        alpha: ((eye.confidence ?? 0.3) * 0.18).clamp(0.05, 0.18),
      )
      ..style = PaintingStyle.fill;

    canvas.drawRect(rect, fillPaint);
    canvas.drawRect(rect, borderPaint);

    if (eye.pupilX != null &&
        eye.pupilY != null &&
        eye.pupilDiameterPx != null) {
      final radius = (eye.pupilDiameterPx! / 2).clamp(3.0, 24.0);
      final pupilCenter = Offset(eye.pupilX!, eye.pupilY!);
      final pupilPaint = Paint()
        ..color = color.withValues(alpha: 0.95)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2;
      final pupilCorePaint = Paint()
        ..color = color.withValues(alpha: 0.95)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(pupilCenter, radius, pupilPaint);
      canvas.drawCircle(pupilCenter, 2.5, pupilCorePaint);
    }

    final textPainter = TextPainter(
      text: TextSpan(
        text: eye.confidence == null
            ? label
            : '$label ${(eye.confidence! * 100).toStringAsFixed(0)}%',
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          shadows: const [Shadow(color: Colors.black, blurRadius: 8)],
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout(maxWidth: size.width * 0.35);

    textPainter.paint(
      canvas,
      Offset(
        rect.left.clamp(4.0, size.width - textPainter.width - 4),
        (rect.top - textPainter.height - 4).clamp(
          4.0,
          size.height - textPainter.height - 4,
        ),
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _PupilDetectionPainter oldDelegate) {
    return oldDelegate.overlayState != overlayState;
  }
}

class _PreviewOverlayState {
  const _PreviewOverlayState({required this.leftEye, required this.rightEye});

  final _PreviewEyeOverlayState? leftEye;
  final _PreviewEyeOverlayState? rightEye;

  factory _PreviewOverlayState.fromMeasurement(EyeMeasurement measurement) {
    return _PreviewOverlayState(
      leftEye: _PreviewEyeOverlayState(
        roiX: measurement.leftEyeRoiX,
        roiY: measurement.leftEyeRoiY,
        roiWidth: measurement.leftEyeRoiWidth,
        roiHeight: measurement.leftEyeRoiHeight,
        pupilX: measurement.leftPupilX,
        pupilY: measurement.leftPupilY,
        pupilDiameterPx: measurement.leftPupilDiameterPx,
        confidence: measurement.leftPupilConfidence,
      ),
      rightEye: _PreviewEyeOverlayState(
        roiX: measurement.rightEyeRoiX,
        roiY: measurement.rightEyeRoiY,
        roiWidth: measurement.rightEyeRoiWidth,
        roiHeight: measurement.rightEyeRoiHeight,
        pupilX: measurement.rightPupilX,
        pupilY: measurement.rightPupilY,
        pupilDiameterPx: measurement.rightPupilDiameterPx,
        confidence: measurement.rightPupilConfidence,
      ),
    );
  }

  static _PreviewOverlayState? lerp({
    required _PreviewOverlayState? previous,
    required _PreviewOverlayState? next,
    required double factor,
  }) {
    if (next == null) {
      return previous;
    }
    if (previous == null) {
      return next;
    }

    return _PreviewOverlayState(
      leftEye: _PreviewEyeOverlayState.lerp(
        previous: previous.leftEye,
        next: next.leftEye,
        factor: factor,
      ),
      rightEye: _PreviewEyeOverlayState.lerp(
        previous: previous.rightEye,
        next: next.rightEye,
        factor: factor,
      ),
    );
  }
}

class _PreviewEyeOverlayState {
  const _PreviewEyeOverlayState({
    required this.roiX,
    required this.roiY,
    required this.roiWidth,
    required this.roiHeight,
    required this.pupilX,
    required this.pupilY,
    required this.pupilDiameterPx,
    required this.confidence,
  });

  final double? roiX;
  final double? roiY;
  final double? roiWidth;
  final double? roiHeight;
  final double? pupilX;
  final double? pupilY;
  final double? pupilDiameterPx;
  final double? confidence;

  static _PreviewEyeOverlayState? lerp({
    required _PreviewEyeOverlayState? previous,
    required _PreviewEyeOverlayState? next,
    required double factor,
  }) {
    if (next == null) {
      return previous;
    }
    if (previous == null) {
      return next;
    }

    return _PreviewEyeOverlayState(
      roiX: _lerpNullable(previous.roiX, next.roiX, factor),
      roiY: _lerpNullable(previous.roiY, next.roiY, factor),
      roiWidth: _lerpNullable(previous.roiWidth, next.roiWidth, factor),
      roiHeight: _lerpNullable(previous.roiHeight, next.roiHeight, factor),
      pupilX: _lerpNullable(previous.pupilX, next.pupilX, factor),
      pupilY: _lerpNullable(previous.pupilY, next.pupilY, factor),
      pupilDiameterPx: _lerpNullable(
        previous.pupilDiameterPx,
        next.pupilDiameterPx,
        factor,
      ),
      confidence: _lerpNullable(previous.confidence, next.confidence, factor),
    );
  }

  static double? _lerpNullable(double? previous, double? next, double factor) {
    if (next == null) {
      return previous;
    }
    if (previous == null) {
      return next;
    }
    return previous + ((next - previous) * factor);
  }
}
