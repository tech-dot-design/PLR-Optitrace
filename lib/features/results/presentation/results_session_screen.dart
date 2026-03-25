import 'package:flutter/material.dart';
import 'package:optitrace/features/results/application/filtered_signal_sample.dart';
import 'package:optitrace/features/results/application/plr_feature_extractor.dart';
import 'package:optitrace/features/results/application/plr_feature_summary.dart';
import 'package:optitrace/features/results/application/pupil_signal_filter.dart';
import 'package:optitrace/features/results/application/session_result_overview.dart';
import 'package:optitrace/features/results/presentation/results_screen.dart';
import 'package:optitrace/features/tracking/data/eye_measurement_repository.dart';
import 'package:optitrace/features/tracking/data/scan_session_repository.dart';
import 'package:optitrace/shared/models/eye_measurement.dart';
import 'package:optitrace/shared/models/scan_session.dart';

class ResultsSessionScreen extends StatelessWidget {
  const ResultsSessionScreen({
    super.key,
    required this.session,
  });

  final ScanSession session;
  final ScanSessionRepository _scanSessionRepository =
      const ScanSessionRepository();
  final EyeMeasurementRepository _eyeMeasurementRepository =
      const EyeMeasurementRepository();
  final PlrFeatureExtractor _plrFeatureExtractor = const PlrFeatureExtractor();
  final PupilSignalFilter _pupilSignalFilter = const PupilSignalFilter();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_ResultsPayload>(
      future: _load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(title: const Text('Latest Scan Result')),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Result loading failed. Reopen the scan result and try again.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        final payload = snapshot.data!;
        return ResultsScreen(
          session: session,
          summary: payload.summary,
          measurements: payload.measurements,
          filteredSignal: payload.filteredSignal,
          recentResults: payload.recentResults,
        );
      },
    );
  }

  Future<_ResultsPayload> _load() async {
    final measurements = await _eyeMeasurementRepository.fetchForSession(
      session.id!,
    );
    final summary = _plrFeatureExtractor.summarize(
      session: session,
      measurements: measurements,
    );
    final filteredSignal = _pupilSignalFilter.filter(measurements);

    final recentSessions = await _scanSessionRepository.fetchRecent(limit: 5);
    final recentResults = <SessionResultOverview>[];
    for (final recentSession in recentSessions) {
      if (recentSession.id == null) {
        continue;
      }

      final recentMeasurements = await _eyeMeasurementRepository.fetchForSession(
        recentSession.id!,
      );
      recentResults.add(
        SessionResultOverview(
          session: recentSession,
          summary: _plrFeatureExtractor.summarize(
            session: recentSession,
            measurements: recentMeasurements,
          ),
        ),
      );
    }

    return _ResultsPayload(
      summary: summary,
      measurements: measurements,
      filteredSignal: filteredSignal,
      recentResults: recentResults,
    );
  }
}

class _ResultsPayload {
  const _ResultsPayload({
    required this.summary,
    required this.measurements,
    required this.filteredSignal,
    required this.recentResults,
  });

  final PlrFeatureSummary summary;
  final List<EyeMeasurement> measurements;
  final List<FilteredSignalSample> filteredSignal;
  final List<SessionResultOverview> recentResults;
}
