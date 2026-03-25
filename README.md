# OptiTrace

OptiTrace is a Flutter-based PLR platform for guided smartphone pupillary light reflex capture, analysis, and longitudinal tracking.

## Vision
OptiTrace is being built as a practical, camera-first PLR system that can support high-quality screening workflows with fast capture, reliable signal extraction, and clinically meaningful physiological metrics.

The product direction is focused on real-world operation: consistent scan quality, low-latency processing, robust behavior across lighting and user variability, and clear report outputs that can fit professional environments.

The platform is actively evolving toward that end-state with ongoing algorithm and validation upgrades.

## Setup
```bash
flutter pub get
flutter analyze
flutter test
```

## Run
```bash
flutter run
```

## Technologies Used
- Flutter (Dart) for cross-platform mobile application development
- Google ML Kit Face Detection for facial and eye contour landmarks
- Camera plugin (`camera`) for real-time device camera streaming
- SQLite (`sqflite`) for local session and frame-level data persistence
- Custom PLR signal-processing pipeline for normalization, filtering, and physiological feature extraction
- Automated quality checks via `flutter analyze` and `flutter test`

## Current Capabilities
- Guided scan workflow with countdown, stimulus, and recovery timing
- Eye-contour-driven pupil detection with confidence scoring and temporal plausibility checks
- Session persistence with per-frame eye and pupil measurements
- Result views with filtered response curve and derived physiological metrics
- History and session trend summaries

## Active Technical References
- [PROJECT_GUIDE.md](PROJECT_GUIDE.md): project framing and high-level structure
- [IMPLEMENTATION_LOG.md](IMPLEMENTATION_LOG.md): milestone-by-milestone implementation history
- [SIGNAL_PROCESSING_PLAN.md](SIGNAL_PROCESSING_PLAN.md): current protocol, active signal pipeline, limitations, and planned eye-first redesign
- [OptiTrace_Conversation.md](OptiTrace_Conversation.md): dated AI-user review log, including current failure analysis and remediation path
- [REAL_WORLD_ROADMAP.md](REAL_WORLD_ROADMAP.md): end-state product vision, real-world use cases, and staged engineering roadmap

## Current App Flow
1. Open the home screen.
2. Start the tracking preview and run a guided scan.
3. Save the scan session and per-frame eye measurements locally.
4. Review filtered signal metrics and the response curve.
5. Browse recent sessions and history summaries.

## Current Engineering Direction
- Move from face-first measurement to eye-first ROI tracking
- Normalize the pupil trace instead of relying on raw pixel diameter
- Align the signal explicitly to the real stimulus onset
- Persist richer quality and confidence metadata
- Continue broad real-device validation before classifier work
