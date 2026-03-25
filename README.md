# OptiTrace

OptiTrace is a Flutter research prototype for guided smartphone pupillary light reflex (PLR) capture, review, and iterative signal-pipeline development.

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

## Current Status
- Guided scan workflow with countdown, stimulus, and recovery timing
- ML Kit face detection plus eye-contour-based pupil proxy estimation
- SQLite persistence for scan sessions and per-frame measurements
- Results screen with filtered signal metrics and response-curve visualization
- Session history and basic trend summaries

## Important Limitation
The current app is not a clinical PLR system and does not yet use a validated pupil-segmentation pipeline. The active signal is still a pupil proxy and is primarily useful for pipeline validation, capture-quality review, and workflow iteration.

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
- Validate behavior on real devices before adding classifier work
