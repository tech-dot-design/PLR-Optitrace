import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:optitrace/features/results/application/filtered_signal_sample.dart';
import 'package:optitrace/features/results/application/plr_feature_summary.dart';
import 'package:optitrace/features/results/application/scan_report_generator.dart';
import 'package:optitrace/features/results/application/session_result_overview.dart';
import 'package:optitrace/features/results/presentation/results_session_screen.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';
import 'package:optitrace/shared/models/scan_session.dart';

class ResultsScreen extends StatelessWidget {
  const ResultsScreen({
    super.key,
    required this.session,
    required this.summary,
    required this.measurements,
    required this.filteredSignal,
    required this.recentResults,
  });

  final ScanSession session;
  final PlrFeatureSummary summary;
  final List<EyeMeasurement> measurements;
  final List<FilteredSignalSample> filteredSignal;
  final List<SessionResultOverview> recentResults;

  @override
  Widget build(BuildContext context) {
    final formatter = DateFormat('MMM d, yyyy  HH:mm:ss');

    return Scaffold(
      appBar: AppBar(title: const Text('Latest Scan Result')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      summary.qualityLabel,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      summary.qualityNotes,
                      style: const TextStyle(
                        color: Colors.white70,
                        height: 1.4,
                      ),
                    ),
                    if (summary.retryRecommended) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3F1D1D),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0x66F97316)),
                        ),
                        child: Text(
                          summary.retryReason ?? 'Retry recommended.',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () {
                            final report = const ScanReportGenerator().generate(
                              session: session,
                              summary: summary,
                            );
                            Clipboard.setData(ClipboardData(text: report));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Scan report copied.'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy),
                          label: const Text('Copy Report'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Session started ${formatter.format(session.startedAt)}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _MetricCard(
              title: 'Signal Quality',
              rows: [
                _MetricRow('Samples', '${summary.sampleCount}'),
                _MetricRow('Valid samples', '${summary.validSampleCount}'),
                _MetricRow(
                  'Rejected samples',
                  '${summary.rejectedSampleCount}',
                ),
                _MetricRow('Longest valid run', '${summary.longestValidRun}'),
                _MetricRow(
                  'Unstable segments',
                  '${summary.unstableSegmentCount}',
                ),
                _MetricRow(
                  'Face detection rate',
                  '${(summary.faceDetectionRate * 100).toStringAsFixed(1)}%',
                ),
                _MetricRow(
                  'Low-confidence rejections',
                  '${summary.lowConfidenceRejectedSampleCount}',
                ),
                _MetricRow(
                  'Average eye-open probability',
                  _format(summary.averageEyeOpenProbability),
                ),
                _MetricRow(
                  'Average pupil confidence',
                  _formatPercent(summary.averagePupilConfidence),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _MetricCard(
              title: 'Derived Pupil Signal',
              rows: [
                _MetricRow('Selected eye', summary.selectedEyeLabel),
                _MetricRow(
                  'Eye-span normalized samples',
                  '${summary.eyeSpanNormalizedSampleCount}',
                ),
                _MetricRow(
                  'Fallback-normalized samples',
                  '${summary.fallbackNormalizedSampleCount}',
                ),
                _MetricRow(
                  'Baseline pupil size',
                  _format(
                    summary.baselinePupilSize,
                    suffix: ' ${summary.signalUnitLabel}',
                  ),
                ),
                _MetricRow(
                  'Baseline std dev',
                  _format(
                    summary.baselineStabilityStdDev,
                    suffix: ' ${summary.signalUnitLabel}',
                  ),
                ),
                _MetricRow(
                  'Baseline range',
                  _format(
                    summary.baselineStabilityRange,
                    suffix: ' ${summary.signalUnitLabel}',
                  ),
                ),
                _MetricRow(
                  'Minimum pupil size',
                  _format(
                    summary.minimumPupilSize,
                    suffix: ' ${summary.signalUnitLabel}',
                  ),
                ),
                _MetricRow(
                  'Maximum pupil size',
                  _format(
                    summary.maximumPupilSize,
                    suffix: ' ${summary.signalUnitLabel}',
                  ),
                ),
                _MetricRow(
                  'Estimated constriction amplitude',
                  _format(
                    summary.estimatedConstrictionAmplitude,
                    suffix: ' ${summary.signalUnitLabel}',
                  ),
                ),
                _MetricRow(
                  'Estimated recovery delta',
                  _format(
                    summary.estimatedRecoveryDelta,
                    suffix: ' ${summary.signalUnitLabel}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _MetricCard(
              title: 'Biological Features',
              rows: [
                _MetricRow(
                  'Latency to onset',
                  _formatInt(summary.latencyMs, suffix: ' ms'),
                ),
                _MetricRow(
                  'Peak constriction',
                  _format(summary.peakConstrictionPercent, suffix: ' %'),
                ),
                _MetricRow(
                  'Peak constriction velocity',
                  _format(
                    summary.peakConstrictionVelocityPerSecond,
                    suffix: ' ${summary.signalUnitLabel}/s',
                  ),
                ),
                _MetricRow(
                  'Recovery percent',
                  _format(summary.recoveryPercent, suffix: ' %'),
                ),
                _MetricRow(
                  'Time to 50% recovery',
                  _formatInt(summary.timeToRecoveryMs, suffix: ' ms'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _MetricCard(
              title: 'Protocol Timing',
              rows: [
                _MetricRow('Countdown', '${session.countdownMs} ms'),
                _MetricRow(
                  'Stimulus offset',
                  '${session.stimulusStartOffsetMs} ms',
                ),
                _MetricRow(
                  'Stimulus duration',
                  '${session.stimulusDurationMs} ms',
                ),
                _MetricRow(
                  'Recovery duration',
                  '${session.recoveryDurationMs} ms',
                ),
                _MetricRow('Total duration', '${session.totalDurationMs} ms'),
              ],
            ),
            const SizedBox(height: 16),
            _PhaseQualityCard(
              phases: [
                summary.baselinePhase,
                summary.stimulusPhase,
                summary.recoveryPhase,
              ],
            ),
            const SizedBox(height: 16),
            _CurveCard(
              filteredSignal: filteredSignal,
              stimulusStartOffsetMs: session.stimulusStartOffsetMs,
              stimulusEndOffsetMs:
                  session.stimulusStartOffsetMs + session.stimulusDurationMs,
            ),
            const SizedBox(height: 16),
            _RecentHistoryCard(
              currentSessionId: session.id,
              recentResults: recentResults,
            ),
          ],
        ),
      ),
    );
  }

  String _format(double? value, {String suffix = ''}) {
    if (value == null) {
      return 'n/a';
    }

    return '${value.toStringAsFixed(2)}$suffix';
  }

  String _formatPercent(double? value) {
    if (value == null) {
      return 'n/a';
    }

    return '${(value * 100).toStringAsFixed(1)}%';
  }

  String _formatInt(int? value, {String suffix = ''}) {
    if (value == null) {
      return 'n/a';
    }
    return '$value$suffix';
  }
}

class _PhaseQualityCard extends StatelessWidget {
  const _PhaseQualityCard({required this.phases});

  final List<PhaseQualitySummary> phases;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Phase Quality',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            for (final phase in phases)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${phase.name}: ${phase.label}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Valid ${phase.validSampleCount} • Rejected ${phase.rejectedSampleCount}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      phase.notes,
                      style: const TextStyle(
                        color: Colors.white70,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.title, required this.rows});

  final String title;
  final List<_MetricRow> rows;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.label,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                    Text(
                      row.value,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CurveCard extends StatelessWidget {
  const _CurveCard({
    required this.filteredSignal,
    required this.stimulusStartOffsetMs,
    required this.stimulusEndOffsetMs,
  });

  final List<FilteredSignalSample> filteredSignal;
  final int stimulusStartOffsetMs;
  final int stimulusEndOffsetMs;

  @override
  Widget build(BuildContext context) {
    final usableMeasurements = filteredSignal
        .where((m) => !m.isRejected && m.filteredValue != null)
        .toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Response Curve',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Current curve shows the selected-eye normalized pupil proxy over time, aligned to the stimulus window and reduced against simple scale drift.',
              style: TextStyle(color: Colors.white70, height: 1.4),
            ),
            const SizedBox(height: 18),
            if (usableMeasurements.length < 2)
              const Text(
                'Not enough pupil-proxy samples were captured to draw a curve.',
                style: TextStyle(color: Colors.white70),
              )
            else
              SizedBox(
                height: 220,
                child: LineChart(
                  LineChartData(
                    minX: usableMeasurements.first.offsetMs.toDouble(),
                    maxX: usableMeasurements.last.offsetMs.toDouble(),
                    lineTouchData: const LineTouchData(enabled: true),
                    gridData: const FlGridData(show: true),
                    titlesData: const FlTitlesData(
                      rightTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      topTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                    ),
                    extraLinesData: ExtraLinesData(
                      verticalLines: [
                        VerticalLine(
                          x: stimulusStartOffsetMs.toDouble(),
                          color: Colors.orangeAccent,
                          strokeWidth: 2,
                        ),
                        VerticalLine(
                          x: stimulusEndOffsetMs.toDouble(),
                          color: Colors.orangeAccent.withValues(alpha: 0.6),
                          strokeWidth: 2,
                        ),
                      ],
                    ),
                    borderData: FlBorderData(show: true),
                    lineBarsData: [
                      LineChartBarData(
                        isCurved: true,
                        color: const Color(0xFF4CC9F0),
                        barWidth: 3,
                        dotData: const FlDotData(show: false),
                        spots: usableMeasurements
                            .map(
                              (m) => FlSpot(
                                m.offsetMs.toDouble(),
                                m.filteredValue!,
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RecentHistoryCard extends StatelessWidget {
  const _RecentHistoryCard({
    required this.currentSessionId,
    required this.recentResults,
  });

  final int? currentSessionId;
  final List<SessionResultOverview> recentResults;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Recent Sessions',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            if (recentResults.isEmpty)
              const Text(
                'No saved session history available.',
                style: TextStyle(color: Colors.white70),
              )
            else
              for (final result in recentResults)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      DateFormat(
                        'MMM d, HH:mm:ss',
                      ).format(result.session.startedAt),
                    ),
                    subtitle: Text(
                      '${result.summary.qualityLabel} • ${result.summary.sampleCount} samples',
                    ),
                    trailing: currentSessionId == result.session.id
                        ? const Text('Current')
                        : const Icon(Icons.chevron_right),
                    onTap: currentSessionId == result.session.id
                        ? null
                        : () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ResultsSessionScreen(
                                  session: result.session,
                                ),
                              ),
                            );
                          },
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _MetricRow {
  const _MetricRow(this.label, this.value);

  final String label;
  final String value;
}
