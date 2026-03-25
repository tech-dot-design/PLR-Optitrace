import 'package:optitrace/features/results/application/plr_feature_summary.dart';
import 'package:optitrace/shared/models/scan_session.dart';

class SessionResultOverview {
  const SessionResultOverview({
    required this.session,
    required this.summary,
  });

  final ScanSession session;
  final PlrFeatureSummary summary;
}
