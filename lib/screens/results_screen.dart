// screens/results_screen.dart
import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../models/detection_result.dart';
import '../utils/helpers.dart';
import 'camera_screen.dart';

class ResultsScreen extends StatefulWidget {
  final ScanResult result;
  const ResultsScreen({super.key, required this.result});
  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen>
    with TickerProviderStateMixin {

  late AnimationController _fadeCtrl, _scoreCtrl;
  late Animation<double>   _fade, _scoreAnim;

  static const _bg      = Color(0xFF080C10);
  static const _surface = Color(0xFF0D1117);
  static const _border  = Color(0xFF1C2530);
  static const _textPri = Color(0xFFE8EDF2);
  static const _textSec = Color(0xFF6B7D8F);
  static const _cyan    = Color(0xFF00D4FF);
  static const _low     = Color(0xFF00E5A0);
  static const _mod     = Color(0xFFFFB627);
  static const _high    = Color(0xFFFF3B5C);
  static const _orange  = Color(0xFFFFB627);

  Color get _rc {
    switch (widget.result.riskLevel) {
      case RiskLevel.low:      return _low;
      case RiskLevel.moderate: return _mod;
      case RiskLevel.high:     return _high;
    }
  }

  String get _rl {
    switch (widget.result.riskLevel) {
      case RiskLevel.low:      return 'CLEAR';
      case RiskLevel.moderate: return 'INCONCLUSIVE';
      case RiskLevel.high:     return 'HIGH RISK';
    }
  }

  IconData get _ri {
    switch (widget.result.riskLevel) {
      case RiskLevel.low:      return Icons.check_circle_outline;
      case RiskLevel.moderate: return Icons.help_outline_rounded;
      case RiskLevel.high:     return Icons.warning_amber_rounded;
    }
  }

  String get _rdesc {
    final r = widget.result;
    if (!r.didPupilReact)
      return 'No measurable pupil constriction detected under ${r.flashDuration.toStringAsFixed(1)} s '
          'direct light. This is a strong impairment indicator. Immediate confirmatory testing required.';
    switch (r.riskLevel) {
      case RiskLevel.low:
        return 'Pupil constricted ${r.constrictionPct.toStringAsFixed(1)} % under direct light – '
            'within the normal ≥ 30 % range. No significant impairment indicators.';
      case RiskLevel.moderate:
        return 'Pupil constricted only ${r.constrictionPct.toStringAsFixed(1)} % – below the '
            'normal 30 % threshold. Confirmatory biological testing recommended.';
      case RiskLevel.high:
        return 'Severely reduced constriction (${r.constrictionPct.toStringAsFixed(1)} %). '
            'Multiple PLR parameters abnormal. Strong impairment indicators.';
    }
  }

  @override
  void initState() {
    super.initState();
    _fadeCtrl  = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 500));
    _scoreCtrl = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 1400));
    _fade      = CurvedAnimation(parent: _fadeCtrl,  curve: Curves.easeOut);
    _scoreAnim = Tween<double>(begin: 0, end: widget.result.score)
        .animate(CurvedAnimation(parent: _scoreCtrl, curve: Curves.easeOutCubic));
    _fadeCtrl.forward();
    Future.delayed(const Duration(milliseconds: 200), () => _scoreCtrl.forward());
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    _scoreCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: FadeTransition(
        opacity: _fade,
        child: SafeArea(
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(child: _header()),
            SliverToBoxAdapter(child: _verdict()),
            SliverToBoxAdapter(child: _gauge()),
            SliverToBoxAdapter(child: _section('PUPIL SIZE  ·  PRE / DURING / POST FLASH',
                _pupilComparison())),
            SliverToBoxAdapter(child: _section('PUPILLARY LIGHT REFLEX CURVE', _plrChart())),
            SliverToBoxAdapter(child: _section('PLR METRICS', _metricGrid())),
            SliverToBoxAdapter(child: _section('ENVIRONMENTAL DATA', _envSection())),
            SliverToBoxAdapter(child: _disclaimer()),
            SliverToBoxAdapter(child: _newScanBtn()),
            const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ]),
        ),
      ),
    );
  }

  // ── HEADER ───────────────────────────────────
  Widget _header() => Container(
    color: _surface,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Row(children: [
      Container(width: 34, height: 34,
          decoration: BoxDecoration(
              border: Border.all(color: _cyan, width: 1.2),
              borderRadius: BorderRadius.circular(8)),
          child: const Icon(Icons.remove_red_eye_outlined, color: _cyan, size: 16)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('OPTITRACE', style: TextStyle(color: _textPri, fontSize: 12,
            fontWeight: FontWeight.bold, letterSpacing: 3)),
        Text('SCAN REPORT  ·  ${formatTimestamp(DateTime.now())}',
            style: const TextStyle(color: _textSec, fontSize: 9, letterSpacing: 1)),
      ])),
      Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(color: _border, borderRadius: BorderRadius.circular(20)),
          child: const Text('AUTHORIZED USE ONLY',
              style: TextStyle(color: _textSec, fontSize: 7, letterSpacing: 1.2))),
    ]),
  );

  // ── VERDICT ──────────────────────────────────
  Widget _verdict() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: _rc.withOpacity(0.07),
          border: Border.all(color: _rc.withOpacity(0.35), width: 1.2),
          borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 42, height: 42,
            decoration: BoxDecoration(color: _rc.withOpacity(0.15), shape: BoxShape.circle),
            child: Icon(_ri, color: _rc, size: 20)),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_rl, style: TextStyle(color: _rc, fontSize: 17,
              fontWeight: FontWeight.bold, letterSpacing: 2)),
          const SizedBox(height: 5),
          Text(_rdesc, style: const TextStyle(color: _textSec, fontSize: 11, height: 1.55)),
        ])),
      ]),
    ),
  );

  // ── GAUGE ────────────────────────────────────
  Widget _gauge() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: _cd(),
      child: Column(children: [
        const Text('IMPAIRMENT RISK SCORE',
            style: TextStyle(color: _textSec, fontSize: 9, letterSpacing: 2)),
        const SizedBox(height: 16),
        AnimatedBuilder(animation: _scoreAnim, builder: (_, __) {
          final val = _scoreAnim.value;
          return Column(children: [
            SizedBox(height: 150, width: double.infinity,
              child: CustomPaint(
                painter: _GaugePainter(value: val, riskColor: _rc, trackColor: _border),
                child: Center(child: Padding(
                  padding: const EdgeInsets.only(top: 36),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(val.toStringAsFixed(0), style: TextStyle(color: _rc,
                        fontSize: 52, fontWeight: FontWeight.bold, height: 1)),
                    const Text('/ 100', style: TextStyle(color: _textSec, fontSize: 12)),
                  ]),
                )),
              ),
            ),
          ]);
        }),
        const SizedBox(height: 10),
        if (!widget.result.didPupilReact)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
                color: _high.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _high.withOpacity(0.3), width: 0.8)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.warning_amber_rounded, color: _high, size: 14),
              const SizedBox(width: 6),
              const Text('NO PUPIL REACTION DETECTED',
                  style: TextStyle(color: _high, fontSize: 10,
                      fontWeight: FontWeight.bold, letterSpacing: 1)),
            ]),
          ),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _sleg('0 – 34',   'CLEAR',        _low),
          _sleg('35 – 64',  'INCONCLUSIVE', _mod),
          _sleg('65 – 100', 'HIGH RISK',    _high),
        ]),
      ]),
    ),
  );

  // ── PUPIL COMPARISON ─────────────────────────
  Widget _pupilComparison() {
    final r    = widget.result;
    final bMax = max(r.baseline, 0.001);
    return Column(children: [
      Row(children: [
        Expanded(child: _snap('PRE-FLASH',
            'Baseline\n(last 1 s before flash)',
            r.preFlashPupilSize, _cyan, r.preFlashPupilSize / bMax, true)),
        const SizedBox(width: 8),
        Expanded(child: _snap('DURING FLASH',
            '${r.flashDuration.toStringAsFixed(1)} s torch-on\nmean',
            r.duringFlashPupilSize, _orange, r.duringFlashPupilSize / bMax, false)),
        const SizedBox(width: 8),
        Expanded(child: _snap('POST-FLASH MIN',
            'Maximum\nconstriction',
            r.postFlashMinSize, _high, r.postFlashMinSize / bMax, false)),
      ]),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: _bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _border, width: 0.5)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('PUPIL CONSTRICTION',
                style: TextStyle(color: _textSec, fontSize: 9, letterSpacing: 1.5)),
            Text('${r.constrictionPct.toStringAsFixed(1)} %',
                style: TextStyle(color: _cCol(r.constrictionPct),
                    fontSize: 18, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 8),
          // Stacked progress bar: post-flash min vs baseline
          ClipRRect(borderRadius: BorderRadius.circular(4),
            child: Stack(children: [
              Container(height: 12, color: _border),
              FractionallySizedBox(
                  widthFactor: (r.postFlashMinSize / bMax).clamp(0.0, 1.0),
                  child: Container(height: 12, color: _high.withOpacity(0.65))),
            ]),
          ),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Post-flash min: ${r.postFlashMinSize.toStringAsFixed(3)}',
                style: const TextStyle(color: _high, fontSize: 9)),
            Text('Baseline: ${r.baseline.toStringAsFixed(3)}',
                style: const TextStyle(color: _cyan, fontSize: 9)),
          ]),
          const SizedBox(height: 7),
          Text(
            r.constrictionPct >= 30
                ? '✓  Normal constriction (≥ 30 %)'
                : r.constrictionPct >= 10
                ? '⚠  Reduced constriction (10 – 30 %)'
                : '✕  No meaningful reaction (< 10 %)',
            style: TextStyle(color: _cCol(r.constrictionPct),
                fontSize: 11, fontWeight: FontWeight.bold),
          ),
        ]),
      ),
    ]);
  }

  Widget _snap(String label, String sub, double val, Color col,
      double frac, bool isBL) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
        color: _bg,
        border: Border.all(
            color: isBL ? col.withOpacity(0.35) : _border.withOpacity(0.5),
            width: isBL ? 1.0 : 0.5),
        borderRadius: BorderRadius.circular(10)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(color: col, fontSize: 7,
          letterSpacing: 1.2, fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      Text(val.toStringAsFixed(3),
          style: TextStyle(color: col, fontSize: 19,
              fontWeight: FontWeight.bold, height: 1)),
      const SizedBox(height: 5),
      ClipRRect(borderRadius: BorderRadius.circular(2),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: frac.clamp(0.0, 1.0)),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOut,
            builder: (_, v, __) => LinearProgressIndicator(
                value: v, minHeight: 3,
                backgroundColor: _border,
                valueColor: AlwaysStoppedAnimation(col.withOpacity(0.7))),
          )),
      const SizedBox(height: 5),
      Text(sub, style: const TextStyle(color: _textSec, fontSize: 7, height: 1.4)),
    ]),
  );

  Color _cCol(double pct) => pct >= 30 ? _low : pct >= 10 ? _mod : _high;

  // ── PLR CHART ────────────────────────────────
  Widget _plrChart() {
    final r     = widget.result;
    final spots = r.samples.map((s) => FlSpot(s.time, s.pupilRatio)).toList();
    final maxT  = r.samples.isNotEmpty
        ? r.samples.last.time.ceilToDouble().clamp(14.0, double.infinity) : 16.0;
    final allY  = r.samples.map((s) => s.pupilRatio).toList();
    final minY  = allY.isEmpty ? 0.0 : (allY.reduce(min) - 0.03).clamp(0.0, 1.0);
    final maxY  = allY.isEmpty ? 1.0 : (allY.reduce(max) + 0.03).clamp(0.0, 1.0);

    return SizedBox(height: 200,
      child: LineChart(LineChartData(
        minX: 0, maxX: maxT, minY: minY, maxY: maxY,
        clipData: FlClipData.all(),
        backgroundColor: Colors.transparent,
        gridData: FlGridData(show: true,
            getDrawingHorizontalLine: (_) => FlLine(color: _border, strokeWidth: 0.6),
            getDrawingVerticalLine:   (_) => FlLine(color: _border, strokeWidth: 0.6)),
        borderData: FlBorderData(show: true,
            border: Border.all(color: _border, width: 0.6)),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true,
              reservedSize: 34,
              getTitlesWidget: (v, _) => Text(v.toStringAsFixed(2),
                  style: const TextStyle(color: _textSec, fontSize: 8)))),
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true,
              reservedSize: 18,
              getTitlesWidget: (v, _) => Text('${v.toInt()}s',
                  style: const TextStyle(color: _textSec, fontSize: 8)))),
          topTitles:   AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        extraLinesData: ExtraLinesData(
          verticalLines: [
            VerticalLine(x: r.flashTime, color: _orange.withOpacity(0.8),
                strokeWidth: 1.2, dashArray: [4, 3],
                label: VerticalLineLabel(show: true, alignment: Alignment.topRight,
                    labelResolver: (_) => ' Flash on',
                    style: TextStyle(color: _orange, fontSize: 8))),
            VerticalLine(x: r.flashEndTime, color: _orange.withOpacity(0.35),
                strokeWidth: 1, dashArray: [3, 3],
                label: VerticalLineLabel(show: true, alignment: Alignment.topRight,
                    labelResolver: (_) => ' Flash off',
                    style: TextStyle(color: _orange.withOpacity(0.6), fontSize: 8))),
          ],
          horizontalLines: [
            HorizontalLine(y: r.baseline, color: _cyan.withOpacity(0.5),
                strokeWidth: 0.8, dashArray: [4, 4],
                label: HorizontalLineLabel(show: true, alignment: Alignment.topRight,
                    labelResolver: (_) => 'Baseline  ',
                    style: TextStyle(color: _cyan, fontSize: 8))),
            HorizontalLine(y: r.postFlashMinSize, color: _high.withOpacity(0.5),
                strokeWidth: 0.8, dashArray: [4, 4],
                label: HorizontalLineLabel(show: true, alignment: Alignment.bottomRight,
                    labelResolver: (_) => 'Min  ',
                    style: TextStyle(color: _high, fontSize: 8))),
          ],
        ),
        lineBarsData: [
          LineChartBarData(spots: spots, isCurved: true, curveSmoothness: 0.25,
              color: _cyan, barWidth: 2,
              dotData: FlDotData(show: false),
              belowBarData: BarAreaData(show: true,
                  gradient: LinearGradient(begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [_cyan.withOpacity(0.14), Colors.transparent]))),
        ],
      )),
    );
  }

  // ── METRIC GRID ──────────────────────────────
  Widget _metricGrid() {
    final r = widget.result;
    final ms = [
      _M('CONSTRICTION',   '${roundTo(r.constrictionPct, 1)} %',  'Normal: ≥ 30 %',
          r.constrictionPct >= 30 ? _S.ok : r.constrictionPct >= 10 ? _S.w : _S.b),
      _M('LATENCY',        '${roundTo(r.latency, 2)} s',           'Normal: < 0.6 s',
          r.latency == 0 ? _S.b : r.latency <= 0.6 ? _S.ok : r.latency <= 1.2 ? _S.w : _S.b),
      _M('RECOVERY TIME',  '${roundTo(r.recoveryTime, 2)} s',      'Normal: < 2.5 s',
          r.recoveryTime == 0 ? _S.b : r.recoveryTime <= 2.5 ? _S.ok
              : r.recoveryTime <= 4.0 ? _S.w : _S.b),
      _M('CONSTRICT ABS',  roundTo(r.constrictionAbs, 3).toString(),'Baseline − Min',
          r.constrictionAbs >= 0.05 ? _S.ok : r.constrictionAbs >= 0.02 ? _S.w : _S.b),
      _M('BASELINE RATIO', roundTo(r.baseline, 3).toString(),      'Pre-flash mean', _S.i),
      _M('AMBIENT LUM',    '${r.ambientLum.toStringAsFixed(0)} / 255', 'Mean crop lum', _S.i),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2, crossAxisSpacing: 8, mainAxisSpacing: 8,
          childAspectRatio: 1.6),
      itemCount: ms.length,
      itemBuilder: (_, i) {
        final m = ms[i];
        final col = m.s == _S.ok ? _low : m.s == _S.w ? _mod : m.s == _S.b ? _high : _cyan;
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: _surface,
              border: Border.all(color: _border, width: 0.5),
              borderRadius: BorderRadius.circular(10)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(children: [
                  Expanded(child: Text(m.label,
                      style: const TextStyle(color: _textSec, fontSize: 8, letterSpacing: 1.5))),
                  Container(width: 7, height: 7,
                      decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
                ]),
                Text(m.val, style: TextStyle(color: col, fontSize: 22,
                    fontWeight: FontWeight.bold, height: 1)),
                Text(m.ref, style: const TextStyle(color: _textSec, fontSize: 8, height: 1.3)),
              ]),
        );
      },
    );
  }

  // ── ENVIRONMENTAL SECTION ────────────────────
  Widget _envSection() {
    final r = widget.result;
    return Column(children: [
      _eRow('Ambient luminance',
          '${r.ambientLum.toStringAsFixed(0)} / 255', r.ambientLum / 255, _cyan),
      const SizedBox(height: 10),
      _eRow('Baseline ratio', r.baseline.toStringAsFixed(3),
          r.baseline.clamp(0.0, 1.0), _low),
      const SizedBox(height: 10),
      _eRow('Post-flash minimum', r.postFlashMinSize.toStringAsFixed(3),
          r.postFlashMinSize.clamp(0.0, 1.0), _high),
      const SizedBox(height: 10),
      _eRow('Flash duration', '${r.flashDuration.toStringAsFixed(1)} s',
          r.flashDuration / 5.0, _orange),
    ]);
  }

  Widget _eRow(String label, String val, double frac, Color col) => Column(children: [
    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: _textSec, fontSize: 11)),
      Text(val, style: const TextStyle(color: _textPri, fontSize: 11,
          fontWeight: FontWeight.bold)),
    ]),
    const SizedBox(height: 5),
    ClipRRect(borderRadius: BorderRadius.circular(3),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: frac.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOut,
          builder: (_, v, __) => LinearProgressIndicator(
              value: v, minHeight: 4,
              backgroundColor: _border,
              valueColor: AlwaysStoppedAnimation(col)),
        )),
  ]);

  // ── DISCLAIMER ───────────────────────────────
  Widget _disclaimer() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: _surface,
          border: Border.all(color: _border, width: 0.5),
          borderRadius: BorderRadius.circular(10)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.info_outline, color: _textSec, size: 13),
        const SizedBox(width: 8),
        const Expanded(child: Text(
            'Preliminary screening only. Not admissible as evidence. '
                'High-risk results require qualified medical review and '
                'confirmatory biological testing (urine / blood / saliva).',
            style: TextStyle(color: _textSec, fontSize: 10, height: 1.6))),
      ]),
    ),
  );

  // ── NEW SCAN ─────────────────────────────────
  Widget _newScanBtn() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
    child: SizedBox(width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () => Navigator.pushReplacement(context,
              MaterialPageRoute(builder: (_) => const CameraScreen())),
          icon: const Icon(Icons.refresh, size: 16),
          label: const Text('NEW SCAN',
              style: TextStyle(letterSpacing: 2, fontSize: 12)),
          style: ElevatedButton.styleFrom(
              backgroundColor: _surface, foregroundColor: _cyan,
              side: const BorderSide(color: _cyan, width: 1),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
        )),
  );

  Widget _section(String title, Widget child) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: _cd(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: _textSec, fontSize: 9,
            letterSpacing: 2, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        child,
      ]),
    ),
  );

  BoxDecoration _cd() => BoxDecoration(color: _surface,
      border: Border.all(color: _border, width: 0.5),
      borderRadius: BorderRadius.circular(14));

  Widget _sleg(String range, String label, Color col) => Column(children: [
    Container(width: 28, height: 3, decoration: BoxDecoration(
        color: col, borderRadius: BorderRadius.circular(2))),
    const SizedBox(height: 4),
    Text(range, style: TextStyle(color: col, fontSize: 8, fontWeight: FontWeight.bold)),
    Text(label, style: const TextStyle(color: _textSec, fontSize: 7)),
  ]);
}

enum _S { ok, w, b, i }
class _M {
  final String label, val, ref; final _S s;
  _M(this.label, this.val, this.ref, this.s);
}

class _GaugePainter extends CustomPainter {
  final double value; final Color riskColor, trackColor;
  _GaugePainter({required this.value, required this.riskColor, required this.trackColor});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2, cy = size.height * 0.75, r = size.width * 0.36;
    const sw = 240.0 * pi / 180.0;
    const st = (180.0 + (360.0 - 240.0) / 2.0) * pi / 180.0;

    void arc(Color c, double s) => canvas.drawArc(
        Rect.fromCircle(center: Offset(cx, cy), radius: r),
        st - pi, s, false,
        Paint()..color = c..style = PaintingStyle.stroke
          ..strokeWidth = 10..strokeCap = StrokeCap.round);

    arc(trackColor, sw);
    arc(riskColor, (value / 100) * sw);

    for (final p in [0.0, 0.35, 0.65, 1.0]) {
      final a = st - pi + p * sw;
      canvas.drawLine(
          Offset(cx + (r + 11) * cos(a), cy + (r + 11) * sin(a)),
          Offset(cx + (r - 11) * cos(a), cy + (r - 11) * sin(a)),
          Paint()..color = trackColor..strokeWidth = 1.2);
    }
  }

  @override
  bool shouldRepaint(_GaugePainter o) => o.value != value || o.riskColor != riskColor;
}