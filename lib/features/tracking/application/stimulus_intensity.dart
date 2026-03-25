enum StimulusIntensity { gentle, medium, strong }

extension StimulusIntensityPresentation on StimulusIntensity {
  String get label {
    switch (this) {
      case StimulusIntensity.gentle:
        return 'Gentle';
      case StimulusIntensity.medium:
        return 'Medium';
      case StimulusIntensity.strong:
        return 'Strong';
    }
  }

  String get description {
    switch (this) {
      case StimulusIntensity.gentle:
        return 'Shortest light pulse for subjects who flinch easily.';
      case StimulusIntensity.medium:
        return 'Balanced light pulse for routine guided scans.';
      case StimulusIntensity.strong:
        return 'Longest light pulse for the strongest stimulus response.';
    }
  }

  Duration get stimulusDuration {
    switch (this) {
      case StimulusIntensity.gentle:
        return const Duration(milliseconds: 320);
      case StimulusIntensity.medium:
        return const Duration(milliseconds: 640);
      case StimulusIntensity.strong:
        return const Duration(milliseconds: 960);
    }
  }

  double get overlayOpacity {
    switch (this) {
      case StimulusIntensity.gentle:
        return 0.20;
      case StimulusIntensity.medium:
        return 0.48;
      case StimulusIntensity.strong:
        return 0.78;
    }
  }
}
