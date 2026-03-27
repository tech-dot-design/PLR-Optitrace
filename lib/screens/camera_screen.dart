// screens/camera_screen.dart
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:fl_chart/fl_chart.dart';

import '../models/detection_result.dart';
import '../services/face_detection_service.dart';
import '../widgets/face_painter.dart';
import 'results_screen.dart';

enum ScanStage { idle, baseline, preFlash, flash, postFlash, done }

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});
  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {

  CameraController?        _controller;
  bool                     _isCameraReady = false;
  final FaceDetectionService _faceService = FaceDetectionService();

  // Overlay: stored as raw image-space coords, converted in LayoutBuilder
  Offset? _eyeImageCoord;
  Size?   _imageSize;

  Timer?    _timer;
  DateTime? _startTime;
  bool      _isCapturing = false;

  // ── Flash config ─────────────────────────────
  static const int    _kFlashMs     = 2500;  // 2.5 s torch
  static const double _kPostWindowS = 8.0;
  static const double _kBaselineS   = 5.0;
  static const double _kPreFlashS   = 1.0;

  ScanStage _stage          = ScanStage.idle;
  bool      _flashOn        = false;
  bool      _flashTriggered = false;
  double    _flashTime      = 0;
  double    _flashEndTime   = 0;

  final List<PupilSample> _samples = [];
  double? _baseline;
  double? _ambientBaseline;
  double? _minPostFlash;
  double? _minPostFlashTime;
  double  _latency      = 0;
  double  _recoveryTime = 0;
  double  _score        = 0;
  bool    _analysisDone = false;

  static const _bg      = Color(0xFF080C10);
  static const _surface = Color(0xFF0D1117);
  static const _border  = Color(0xFF1C2530);
  static const _cyan    = Color(0xFF00D4FF);
  static const _orange  = Color(0xFFFFB627);
  static const _green   = Color(0xFF00E5A0);
  static const _red     = Color(0xFFFF3B5C);

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    final cameras = await availableCameras();
    final backCam = cameras.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    _controller = CameraController(
      backCam, ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    await _controller!.initialize();
    if (!mounted) return;
    setState(() => _isCameraReady = true);
    _startScan();
  }

  void _startScan() {
    _startTime = DateTime.now();
    _stage     = ScanStage.baseline;
    _timer = Timer.periodic(const Duration(milliseconds: 300), (_) async {
      if (_controller == null || !_controller!.value.isInitialized ||
          _isCapturing || _stage == ScanStage.done) return;
      _isCapturing = true;
      try { await _processSample(); } catch (e) { debugPrint('OptiTrace: $e'); }
      _isCapturing = false;
    });
  }

  Future<void> _processSample() async {
    final file  = await _controller!.takePicture();
    final bytes = await File(file.path).readAsBytes();
    final orig  = img.decodeImage(bytes);
    if (orig == null) return;

    _imageSize = Size(orig.width.toDouble(), orig.height.toDouble());

    final inputImage = InputImage.fromFilePath(file.path);
    final faces      = await _faceService.detectFaces(inputImage);
    if (faces.isEmpty) return;

    final leftEye = faces.first.landmarks[FaceLandmarkType.leftEye];
    if (leftEye == null) return;

    final ex = leftEye.position.x.toDouble();
    final ey = leftEye.position.y.toDouble();
    if (mounted) setState(() => _eyeImageCoord = Offset(ex, ey));

    // Crop in image space
    const half = 80.0;
    final x = (ex - half).toInt().clamp(0, orig.width  - 1);
    final y = (ey - half).toInt().clamp(0, orig.height - 1);
    final w = (half * 2).toInt().clamp(1, orig.width  - x);
    final h = (half * 2).toInt().clamp(1, orig.height - y);

    final gray = img.grayscale(img.copyCrop(orig, x: x, y: y, width: w, height: h));

    double totalLum = 0;
    int darkPx = 0;
    final total = gray.width * gray.height;
    for (int j = 0; j < gray.height; j++) {
      for (int i = 0; i < gray.width; i++) {
        final lum = img.getLuminance(gray.getPixel(i, j));
        totalLum += lum;
        if (lum < 45) darkPx++;
      }
    }

    final t = DateTime.now().difference(_startTime!).inMilliseconds / 1000.0;
    final sample = PupilSample(t, darkPx.toDouble(), total.toDouble(), totalLum / total);
    _samples.add(sample);
    await _advanceStage(t, sample);
    if (mounted) setState(() {});
  }

  Future<void> _advanceStage(double t, PupilSample s) async {
    switch (_stage) {
      case ScanStage.baseline:
        if (t >= _kBaselineS && _samples.length >= 10) {
          _computeBaseline();
          _stage = ScanStage.preFlash;
        }
        break;

      case ScanStage.preFlash:
        if (t >= _kBaselineS + _kPreFlashS && !_flashTriggered) {
          _stage = ScanStage.flash;
          _triggerFlash(t); // async fire-and-forget
        }
        break;

      case ScanStage.flash:
        break;

      case ScanStage.postFlash:
        if (t > _flashEndTime && t < _flashEndTime + 5.0) {
          if (_minPostFlash == null || s.pupilRatio < _minPostFlash!) {
            _minPostFlash     = s.pupilRatio;
            _minPostFlashTime = t;
          }
        }
        final postCount = _samples.where((p) => p.time > _flashEndTime).length;
        if (t > _flashEndTime + _kPostWindowS && postCount >= 8 && !_analysisDone) {
          _computeMetrics();
          _stage = ScanStage.done;
          await Future.delayed(const Duration(milliseconds: 400));
          _navigateToResults();
        }
        break;

      case ScanStage.done:
      case ScanStage.idle:
        break;
    }
  }

  void _computeBaseline() {
    final b = _samples.where((s) => s.time < _kBaselineS).toList();
    if (b.isEmpty) return;
    _baseline        = b.map((s) => s.pupilRatio).reduce((a, v) => a + v) / b.length;
    _ambientBaseline = b.map((s) => s.ambientLum).reduce((a, v) => a + v) / b.length;
  }

  Future<void> _triggerFlash(double t) async {
    _flashTriggered = true;
    _flashTime      = t;
    _flashOn        = true;
    if (mounted) setState(() {});

    await _controller!.setFlashMode(FlashMode.torch);
    await Future.delayed(const Duration(milliseconds: _kFlashMs));
    await _controller!.setFlashMode(FlashMode.off);

    _flashOn      = false;
    _flashEndTime = DateTime.now().difference(_startTime!).inMilliseconds / 1000.0;
    _stage        = ScanStage.postFlash;
    if (mounted) setState(() {});
  }

  void _computeMetrics() {
    if (_baseline == null) return;
    final minR = _minPostFlash ?? _baseline!;
    final minT = _minPostFlashTime ?? _flashEndTime;
    final cAbs = (_baseline! - minR).clamp(0.0, 1.0);
    final cPct = _baseline! > 0 ? (cAbs / _baseline! * 100) : 0.0;

    // Latency
    _latency = 0;
    for (final s in _samples) {
      if (s.time > _flashTime && s.pupilRatio < _baseline! * 0.90) {
        _latency = s.time - _flashTime;
        break;
      }
    }

    // Recovery
    _recoveryTime = 0;
    if (cAbs > 0) {
      final threshold = minR + cAbs * 0.50;
      for (final s in _samples) {
        if (s.time > minT && s.pupilRatio >= threshold) {
          _recoveryTime = s.time - _flashEndTime;
          break;
        }
      }
    }

    _score        = _computeScore(cPct, _latency, _recoveryTime);
    _analysisDone = true;
  }

  // Score: 70 % constriction, 15 % latency, 15 % recovery
  double _computeScore(double cPct, double lat, double rec) {
    double cScore;
    if (cPct >= 30)      cScore = 0.0;
    else if (cPct >= 10) cScore = (30.0 - cPct) / 20.0;
    else                 cScore = 1.0;
    final lScore = _sigmoid((lat - 0.6) / 0.5);
    final rScore = _sigmoid((rec - 2.5) / 1.0);
    return ((cScore * 0.70 + lScore * 0.15 + rScore * 0.15) * 100).clamp(0, 100);
  }

  double _sigmoid(double x) => 1.0 / (1.0 + exp(-x));

  void _navigateToResults() {
    if (!mounted) return;
    _timer?.cancel();

    final b    = _baseline ?? 0.0;
    final minR = _minPostFlash ?? b;
    final cAbs = (b - minR).clamp(0.0, 1.0);
    final cPct = b > 0 ? cAbs / b * 100 : 0.0;

    final pre = _samples
        .where((s) => s.time >= _flashTime - 1.0 && s.time < _flashTime)
        .toList();
    final preMean = pre.isEmpty ? b
        : pre.map((s) => s.pupilRatio).reduce((a, v) => a + v) / pre.length;

    final during = _samples
        .where((s) => s.time >= _flashTime && s.time <= _flashEndTime)
        .toList();
    final duringMean = during.isEmpty ? b
        : during.map((s) => s.pupilRatio).reduce((a, v) => a + v) / during.length;

    final recThreshold = minR + cAbs * 0.50;
    double recRatio = minR;
    for (final s in _samples) {
      if (s.time > (_minPostFlashTime ?? _flashEndTime) && s.pupilRatio >= recThreshold) {
        recRatio = s.pupilRatio;
        break;
      }
    }

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => ResultsScreen(
          result: ScanResult(
            samples:              List.unmodifiable(_samples),
            flashTime:            _flashTime,
            flashEndTime:         _flashEndTime,
            flashDuration:        _kFlashMs / 1000.0,
            preFlashPupilSize:    preMean,
            duringFlashPupilSize: duringMean,
            postFlashMinSize:     minR,
            postFlashRecovery:    recRatio,
            baseline:             b,
            ambientLum:           _ambientBaseline ?? 128,
            constrictionAbs:      cAbs,
            constrictionPct:      cPct,
            latency:              _latency,
            recoveryTime:         _recoveryTime,
            score:                _score,
          ),
        ),
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  void _resetScan() {
    _timer?.cancel();
    _timer = null;
    setState(() {
      _samples.clear();
      _startTime = null; _baseline = null; _ambientBaseline = null;
      _minPostFlash = null; _minPostFlashTime = null;
      _latency = 0; _recoveryTime = 0; _score = 0;
      _analysisDone = false; _flashTriggered = false; _flashOn = false;
      _flashTime = 0; _flashEndTime = 0; _isCapturing = false;
      _eyeImageCoord = null; _stage = ScanStage.idle;
    });
    _startScan();
  }

  // ─────────────────────────────────────────────
  //  Overlay: BoxFit.cover coordinate mapping
  //  CameraPreview uses cover → scale = max(rW/iW, rH/iH)
  //  Image is centred; compute the crop offset.
  // ─────────────────────────────────────────────
  Widget _buildEyeOverlay(double rW, double rH, Offset eyeImg, Size imgSize) {
    final scale   = max(rW / imgSize.width, rH / imgSize.height);
    final offsetX = (rW - imgSize.width  * scale) / 2;
    final offsetY = (rH - imgSize.height * scale) / 2;
    final rect = Rect.fromCenter(
      center: Offset(eyeImg.dx * scale + offsetX, eyeImg.dy * scale + offsetY),
      width: 72, height: 72,
    );
    return CustomPaint(size: Size(rW, rH), painter: FacePainter(rect));
  }

  // ─────────────────────────────────────────────
  //  Graph
  // ─────────────────────────────────────────────
  Widget _buildGraph() {
    if (_samples.length < 2) {
      return Center(child: Text('Detecting eye…',
          style: TextStyle(color: Colors.white24, fontSize: 10, letterSpacing: 1.5)));
    }

    final spots = _samples.map((s) => FlSpot(s.time, s.pupilRatio)).toList();
    final maxT  = _samples.last.time.ceilToDouble().clamp(15.0, double.infinity);
    final allY  = _samples.map((s) => s.pupilRatio).toList();
    final minY  = (allY.reduce(min) - 0.05).clamp(0.0, 1.0);
    final maxY  = (allY.reduce(max) + 0.05).clamp(0.0, 1.0);

    final vLines = <VerticalLine>[];
    if (_flashTriggered) {
      vLines.add(VerticalLine(
        x: _flashTime, color: _orange.withOpacity(0.8),
        strokeWidth: 1.2, dashArray: [4, 3],
        label: VerticalLineLabel(show: true, alignment: Alignment.topRight,
            labelResolver: (_) => ' Flash on',
            style: TextStyle(color: _orange, fontSize: 7)),
      ));
      if (_flashEndTime > 0) {
        vLines.add(VerticalLine(
          x: _flashEndTime, color: _orange.withOpacity(0.35),
          strokeWidth: 1, dashArray: [3, 3],
          label: VerticalLineLabel(show: true, alignment: Alignment.topRight,
              labelResolver: (_) => ' Flash off',
              style: TextStyle(color: _orange.withOpacity(0.6), fontSize: 7)),
        ));
      }
    }

    final hLines = <HorizontalLine>[];
    if (_baseline != null) {
      hLines.add(HorizontalLine(
        y: _baseline!, color: _cyan.withOpacity(0.5),
        strokeWidth: 0.8, dashArray: [4, 4],
        label: HorizontalLineLabel(show: true, alignment: Alignment.topRight,
            labelResolver: (_) => 'baseline ',
            style: TextStyle(color: _cyan, fontSize: 7)),
      ));
    }
    if (_minPostFlash != null) {
      hLines.add(HorizontalLine(
        y: _minPostFlash!, color: _red.withOpacity(0.5),
        strokeWidth: 0.8, dashArray: [4, 4],
        label: HorizontalLineLabel(show: true, alignment: Alignment.bottomRight,
            labelResolver: (_) => 'min ',
            style: TextStyle(color: _red, fontSize: 7)),
      ));
    }

    return Padding(
      padding: const EdgeInsets.only(right: 6, top: 4, bottom: 2),
      child: LineChart(LineChartData(
        minX: 0, maxX: maxT, minY: minY, maxY: maxY,
        clipData: FlClipData.all(),
        backgroundColor: Colors.transparent,
        gridData: FlGridData(show: true,
            getDrawingHorizontalLine: (_) => FlLine(color: _border, strokeWidth: 0.6),
            getDrawingVerticalLine:   (_) => FlLine(color: _border, strokeWidth: 0.6)),
        borderData: FlBorderData(show: true, border: Border.all(color: _border, width: 0.6)),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (v, _) => Text(v.toStringAsFixed(2),
                  style: TextStyle(color: Colors.white24, fontSize: 7)))),
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true,
              reservedSize: 16,
              getTitlesWidget: (v, _) => Text('${v.toInt()}s',
                  style: TextStyle(color: Colors.white24, fontSize: 7)))),
          topTitles:   AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        extraLinesData: ExtraLinesData(
            verticalLines: vLines, horizontalLines: hLines),
        lineBarsData: [
          LineChartBarData(
            spots: spots, isCurved: true, curveSmoothness: 0.25,
            color: _cyan, barWidth: 1.8,
            dotData: FlDotData(show: false),
            belowBarData: BarAreaData(show: true, color: _cyan.withOpacity(0.06)),
          ),
        ],
      )),
    );
  }

  // helpers
  String get _stageLabel {
    switch (_stage) {
      case ScanStage.idle:      return 'Initialising…';
      case ScanStage.baseline:  return 'Measuring baseline…';
      case ScanStage.preFlash:  return 'Standby…';
      case ScanStage.flash:     return '⚡  Flash active';
      case ScanStage.postFlash: return 'Recording response…';
      case ScanStage.done:      return 'Complete';
    }
  }

  Color get _stageColor {
    if (_stage == ScanStage.flash)     return _orange;
    if (_stage == ScanStage.done)      return _green;
    if (_stage == ScanStage.postFlash) return _cyan;
    return Colors.white54;
  }

  double get _scanProgress {
    if (_startTime == null) return 0;
    final total   = _kBaselineS + _kPreFlashS + _kFlashMs / 1000.0 + _kPostWindowS;
    final elapsed = DateTime.now().difference(_startTime!).inMilliseconds / 1000.0;
    return (elapsed / total).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    _faceService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isCameraReady) {
      return Scaffold(backgroundColor: _bg, body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(color: _cyan, strokeWidth: 1.5),
          const SizedBox(height: 16),
          Text('Initialising camera…',
              style: TextStyle(color: Colors.white38, fontSize: 11, letterSpacing: 1.5)),
        ]),
      ));
    }

    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [

            // TOP BAR
            Container(height: 44, color: _surface,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(children: [
                const Icon(Icons.remove_red_eye_outlined, color: _cyan, size: 16),
                const SizedBox(width: 8),
                const Text('OPTITRACE', style: TextStyle(
                    color: Color(0xFFE8EDF2), fontSize: 12,
                    fontWeight: FontWeight.bold, letterSpacing: 3)),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: _border,
                      borderRadius: BorderRadius.circular(12)),
                  child: Text('SCAN IN PROGRESS',
                      style: TextStyle(color: Colors.white38, fontSize: 8, letterSpacing: 1.5)),
                ),
              ]),
            ),

            // CAMERA + OVERLAY
            Expanded(
              flex: 5,
              child: LayoutBuilder(builder: (context, constraints) {
                final rW = constraints.maxWidth;
                final rH = constraints.maxHeight;
                return Stack(fit: StackFit.expand, children: [
                  CameraPreview(_controller!),

                  // Vignette
                  IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(
                    gradient: RadialGradient(center: Alignment.center, radius: 0.9,
                        colors: [Colors.transparent, Colors.black.withOpacity(0.3)]),
                  ))),

                  // ── EYE OVERLAY (cover-fit corrected) ──
                  if (_eyeImageCoord != null && _imageSize != null)
                    _buildEyeOverlay(rW, rH, _eyeImageCoord!, _imageSize!),

                  // Flash tint
                  if (_flashOn)
                    IgnorePointer(child: Container(color: Colors.white.withOpacity(0.05))),

                  // Stage badge
                  Positioned(top: 10, left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.65),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _stageColor.withOpacity(0.4), width: 0.5),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(width: 6, height: 6,
                            decoration: BoxDecoration(color: _stageColor, shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        Text(_stageLabel,
                            style: TextStyle(color: _stageColor, fontSize: 11,
                                fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),

                  // Sample counter
                  Positioned(top: 10, right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(color: Colors.black.withOpacity(0.65),
                          borderRadius: BorderRadius.circular(8)),
                      child: Text('${_samples.length} samples',
                          style: TextStyle(color: Colors.white38, fontSize: 9, letterSpacing: 1)),
                    ),
                  ),

                  // Progress bar
                  Positioned(left: 0, right: 0, bottom: 0,
                    child: LinearProgressIndicator(
                      value: _scanProgress, minHeight: 2,
                      backgroundColor: Colors.transparent,
                      valueColor: AlwaysStoppedAnimation(_stageColor.withOpacity(0.7)),
                    ),
                  ),
                ]);
              }),
            ),

            // LIVE GRAPH
            Expanded(
              flex: 3,
              child: Container(
                color: _surface,
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.only(left: 4, bottom: 2),
                      child: Text('PUPIL RATIO  ·  LIVE',
                          style: TextStyle(color: Colors.white24, fontSize: 7, letterSpacing: 2))),
                  Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(6),
                      child: Container(color: _bg, child: _buildGraph()))),
                ]),
              ),
            ),

            // BOTTOM BAR
            Container(color: _surface,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(children: [
                if (_baseline != null) ...[
                  _liveMetric('PRE-FLASH', _baseline!.toStringAsFixed(3), _cyan),
                  const SizedBox(width: 16),
                ],
                if (_minPostFlash != null) ...[
                  _liveMetric('POST-FLASH MIN', _minPostFlash!.toStringAsFixed(3), _red),
                  const SizedBox(width: 16),
                ],
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: _resetScan,
                  icon: const Icon(Icons.refresh, size: 14),
                  label: const Text('RESET',
                      style: TextStyle(letterSpacing: 1.5, fontSize: 11)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _border, foregroundColor: Colors.white60,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  ),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _liveMetric(String label, String value, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: TextStyle(color: Colors.white24, fontSize: 7, letterSpacing: 1.5)),
      Text(value, style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.bold)),
    ],
  );
}