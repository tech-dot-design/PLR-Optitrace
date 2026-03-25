import 'package:flutter/material.dart';
import 'package:optitrace/features/results/application/plr_feature_extractor.dart';
import 'package:optitrace/features/results/presentation/history_screen.dart';
import 'package:optitrace/features/results/presentation/results_session_screen.dart';
import 'package:optitrace/features/tracking/data/eye_measurement_repository.dart';
import 'package:optitrace/features/tracking/data/scan_session_repository.dart';
import 'package:optitrace/features/tracking/presentation/tracking_screen.dart';
import 'package:optitrace/shared/models/scan_session.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScanSessionRepository _scanSessionRepository =
      const ScanSessionRepository();
  final EyeMeasurementRepository _eyeMeasurementRepository =
      const EyeMeasurementRepository();
  final PlrFeatureExtractor _plrFeatureExtractor = const PlrFeatureExtractor();

  late Future<ScanSession?> _latestSessionFuture;

  @override
  void initState() {
    super.initState();
    _latestSessionFuture = _scanSessionRepository.fetchLatest();
  }

  Future<void> _refreshLatestSession() async {
    setState(() {
      _latestSessionFuture = _scanSessionRepository.fetchLatest();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('OptiTrace Pro')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ListView(
                  children: [
                    const SizedBox(height: 8),
                    const Text(
                      'Step 4: Results Layer',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Capture the scan, derive coarse PLR-style features from saved eye geometry, and review the latest session result.',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF22C55E),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Text(
                                  'Camera Ready',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Tracking now initializes the preferred camera only when you open the scan screen. That keeps iPhone app launch independent from camera bootstrap.',
                              style: TextStyle(color: Colors.white70, height: 1.4),
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'The current results layer uses saved eye geometry and face-tracking quality as a validation signal. It is not yet a clinical PLR metric pipeline.',
                              style: TextStyle(color: Colors.white70, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    FutureBuilder<ScanSession?>(
                      future: _latestSessionFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Card(
                            child: Padding(
                              padding: EdgeInsets.all(20),
                              child: Center(child: CircularProgressIndicator()),
                            ),
                          );
                        }

                        final session = snapshot.data;
                        if (session == null || session.id == null) {
                          return const Card(
                            child: Padding(
                              padding: EdgeInsets.all(20),
                              child: Text(
                                'No saved scan yet. Run a guided scan to populate the first result summary.',
                                style: TextStyle(color: Colors.white70, height: 1.4),
                              ),
                            ),
                          );
                        }

                        return FutureBuilder(
                          future: _eyeMeasurementRepository.fetchForSession(session.id!),
                          builder: (context, measurementSnapshot) {
                            if (measurementSnapshot.connectionState ==
                                ConnectionState.waiting) {
                              return const Card(
                                child: Padding(
                                  padding: EdgeInsets.all(20),
                                  child: Center(child: CircularProgressIndicator()),
                                ),
                              );
                            }

                            final measurements =
                                measurementSnapshot.data ?? const [];
                            final summary = _plrFeatureExtractor.summarize(
                              session: session,
                              measurements: measurements,
                            );

                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Latest Result',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      '${summary.qualityLabel} with ${summary.sampleCount} samples and ${(summary.faceDetectionRate * 100).toStringAsFixed(1)}% face detection coverage.',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    ElevatedButton.icon(
                                      onPressed: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => ResultsSessionScreen(
                                              session: session,
                                            ),
                                          ),
                                        );
                                      },
                                      icon: const Icon(Icons.insights),
                                      label: const Text('View Latest Result'),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'Operator Notes',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 12),
                            Text(
                              '1. Keep the phone at eye level.\n2. Keep ambient lighting as stable as possible.\n3. Current results summarize eye geometry, not pupil diameter.\n4. Treat low-confidence summaries as invalid capture attempts.',
                              style: TextStyle(color: Colors.white70, height: 1.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const TrackingScreen(),
                      ),
                    );
                    await _refreshLatestSession();
                  },
                  icon: const Icon(Icons.videocam),
                  label: const Text('Open Tracking Preview'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => HistoryScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.history),
                  label: const Text('Open Scan History'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
