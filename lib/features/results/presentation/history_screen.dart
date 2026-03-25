import 'package:flutter/material.dart';
import 'package:optitrace/features/results/application/history_analytics.dart';
import 'package:optitrace/features/results/application/history_summary.dart';
import 'package:optitrace/features/results/application/plr_feature_extractor.dart';
import 'package:optitrace/features/results/application/session_result_overview.dart';
import 'package:optitrace/features/results/presentation/results_session_screen.dart';
import 'package:optitrace/features/tracking/data/eye_measurement_repository.dart';
import 'package:optitrace/features/tracking/data/scan_session_repository.dart';

enum HistoryFilter { all, usable, retryRecommended }

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  final ScanSessionRepository _scanSessionRepository =
      const ScanSessionRepository();
  final EyeMeasurementRepository _eyeMeasurementRepository =
      const EyeMeasurementRepository();
  final PlrFeatureExtractor _plrFeatureExtractor = const PlrFeatureExtractor();
  final HistoryAnalytics _historyAnalytics = const HistoryAnalytics();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_HistoryPayload>(
      future: _load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(title: const Text('Scan History')),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'History loading failed. Reopen the screen and try again.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        final payload = snapshot.data!;
        return _HistoryView(payload: payload);
      },
    );
  }

  Future<_HistoryPayload> _load() async {
    final sessions = await _scanSessionRepository.fetchRecent(limit: 20);
    final overviews = <SessionResultOverview>[];
    for (final session in sessions) {
      if (session.id == null) {
        continue;
      }

      final measurements = await _eyeMeasurementRepository.fetchForSession(
        session.id!,
      );
      overviews.add(
        SessionResultOverview(
          session: session,
          summary: _plrFeatureExtractor.summarize(
            session: session,
            measurements: measurements,
          ),
        ),
      );
    }

    return _HistoryPayload(
      sessions: overviews,
      summary: _historyAnalytics.summarize(overviews),
    );
  }
}

class _HistoryView extends StatefulWidget {
  const _HistoryView({required this.payload});

  final _HistoryPayload payload;

  @override
  State<_HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<_HistoryView> {
  HistoryFilter _filter = HistoryFilter.all;

  @override
  Widget build(BuildContext context) {
    final filteredSessions = widget.payload.sessions.where((session) {
      switch (_filter) {
        case HistoryFilter.all:
          return true;
        case HistoryFilter.usable:
          return session.summary.qualityLabel == 'Usable signal';
        case HistoryFilter.retryRecommended:
          return session.summary.retryRecommended;
      }
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Scan History')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _HistorySummaryCard(summary: widget.payload.summary),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _filter == HistoryFilter.all,
                  onSelected: (_) =>
                      setState(() => _filter = HistoryFilter.all),
                ),
                ChoiceChip(
                  label: const Text('Usable'),
                  selected: _filter == HistoryFilter.usable,
                  onSelected: (_) =>
                      setState(() => _filter = HistoryFilter.usable),
                ),
                ChoiceChip(
                  label: const Text('Retry'),
                  selected: _filter == HistoryFilter.retryRecommended,
                  onSelected: (_) =>
                      setState(() => _filter = HistoryFilter.retryRecommended),
                ),
              ],
            ),
            const SizedBox(height: 16),
            for (final session in filteredSessions)
              Card(
                child: ListTile(
                  title: Text(session.summary.qualityLabel),
                  subtitle: Text(
                    '${session.session.startedAt} • ${session.summary.sampleCount} samples',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            ResultsSessionScreen(session: session.session),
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

class _HistorySummaryCard extends StatelessWidget {
  const _HistorySummaryCard({required this.summary});

  final HistorySummary summary;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'History Trends',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Text('Sessions: ${summary.totalSessions}'),
            Text('Usable sessions: ${summary.usableSessions}'),
            Text('Retry recommended: ${summary.retryRecommendedSessions}'),
            Text(
              'Average amplitude: ${summary.averageAmplitude?.toStringAsFixed(2) ?? 'n/a'} % reference scale',
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryPayload {
  const _HistoryPayload({required this.sessions, required this.summary});

  final List<SessionResultOverview> sessions;
  final HistorySummary summary;
}
