import 'dart:math';

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:optitrace/features/tracking/application/camera_image_luminance_reader.dart';

class EyeRegionPupilEstimator {
  const EyeRegionPupilEstimator({
    CameraImageLuminanceReader luminanceReader =
        const CameraImageLuminanceReader(),
  }) : _luminanceReader = luminanceReader;

  final CameraImageLuminanceReader _luminanceReader;

  PupilEstimate? estimate({
    required CameraImage image,
    required FaceContour? contour,
    required double? eyeOpenProbability,
    Point<double>? priorCenter,
    double? priorDiameterPx,
  }) {
    if (contour == null || contour.points.length < 4) {
      return null;
    }

    final points = contour.points
        .map((point) => Point<double>(point.x.toDouble(), point.y.toDouble()))
        .toList();

    double minX = points.first.x;
    double maxX = points.first.x;
    double minY = points.first.y;
    double maxY = points.first.y;
    for (final point in points) {
      if (point.x < minX) minX = point.x;
      if (point.x > maxX) maxX = point.x;
      if (point.y < minY) minY = point.y;
      if (point.y > maxY) maxY = point.y;
    }

    final startX = max(0, minX.floor());
    final endX = min(image.width - 1, maxX.ceil());
    final startY = max(0, minY.floor());
    final endY = min(image.height - 1, maxY.ceil());

    if (endX <= startX || endY <= startY) {
      return null;
    }

    const sampleStep = 2;
    final contourCenter = _centroid(points);
    final boundsWidth = maxX - minX;
    final boundsHeight = maxY - minY;
    final priorInsideContour = priorCenter != null
        ? _pointInPolygon(priorCenter.x, priorCenter.y, points)
        : false;
    final searchCenter = priorInsideContour ? priorCenter : contourCenter;
    final searchRadiusX =
        (priorDiameterPx == null ? boundsWidth * 0.34 : priorDiameterPx * 2.6)
            .clamp(8.0, max(boundsWidth * 0.45, 8.0));
    final searchRadiusY =
        (priorDiameterPx == null ? boundsHeight * 0.22 : priorDiameterPx * 1.8)
            .clamp(5.0, max(boundsHeight * 0.3, 5.0));
    final centralMinX = searchCenter.x - searchRadiusX;
    final centralMaxX = searchCenter.x + searchRadiusX;
    final centralMinY = searchCenter.y - searchRadiusY;
    final centralMaxY = searchCenter.y + searchRadiusY;
    final candidates = <_LumaSample>[];
    for (var y = startY; y <= endY; y += sampleStep) {
      for (var x = startX; x <= endX; x += sampleStep) {
        if (!_pointInPolygon(x + 0.5, y + 0.5, points)) {
          continue;
        }

        final inCentralWindow =
            x >= centralMinX &&
            x <= centralMaxX &&
            y >= centralMinY &&
            y <= centralMaxY;
        if (!inCentralWindow) {
          continue;
        }

        final luminance = _luminanceReader.luminanceAt(image, x, y);
        if (luminance == null) {
          continue;
        }
        candidates.add(_LumaSample(x.toDouble(), y.toDouble(), luminance));
      }
    }

    if (candidates.length < 6) {
      return null;
    }

    final luminances = candidates.map((sample) => sample.luminance).toList()
      ..sort();
    final minLuma = luminances.first;
    final maxLuma = luminances.last;
    final medianLuma = _percentile(luminances, 0.5);
    final lowerQuartile = _percentile(luminances, 0.25);

    final openness = (eyeOpenProbability ?? 0.6).clamp(0.15, 1.0);
    final threshold = min(
      medianLuma -
          ((medianLuma - lowerQuartile) * (1.0 + ((1 - openness) * 0.5))),
      minLuma + ((maxLuma - minLuma) * (0.24 + ((1 - openness) * 0.12))),
    );
    final darkSamples = candidates
        .where((sample) => sample.luminance <= threshold)
        .toList();
    final selected = _selectBestCluster(
      darkSamples: darkSamples,
      contourCenter: contourCenter,
      sampleStep: sampleStep,
      maxLuma: maxLuma,
      medianLuma: medianLuma,
      boundsWidth: boundsWidth,
      boundsHeight: boundsHeight,
      priorCenter: priorInsideContour ? priorCenter : null,
      priorDiameterPx: priorDiameterPx,
    );
    if (selected == null) {
      return null;
    }

    final estimatedArea = selected.samples.length * sampleStep * sampleStep;
    final diameterPx = sqrt((estimatedArea / pi)) * 2;
    final darknessSpread = (maxLuma - minLuma).clamp(0.0, 255.0);
    final darkRatio = selected.samples.length / candidates.length;
    final centerDistance = _distance(selected.center, contourCenter);
    final referenceRadius = max(boundsWidth, boundsHeight) * 0.35;
    final priorDistanceScore = priorInsideContour
        ? (1 -
                  (_distance(selected.center, priorCenter) /
                      max(priorDiameterPx ?? 12, 12) /
                      2.6))
              .clamp(0.0, 1.0)
        : 0.5;
    final confidence =
        ((darknessSpread / 255.0) * 0.55) +
        ((1 - (darkRatio - 0.16).abs().clamp(0.0, 0.5) / 0.5) * 0.15) +
        ((openness - 0.15) / 0.85 * 0.12) +
        (selected.compactness * 0.05) +
        (selected.shapeScore * 0.04) +
        (selected.edgeScore * 0.03) +
        ((1 - (centerDistance / max(referenceRadius, 1))).clamp(0.0, 1.0) *
            0.04) +
        (selected.sizeScore * 0.04) +
        (priorDistanceScore * 0.03);
    if (selected.compactness < 0.12 ||
        selected.shapeScore < 0.08 ||
        selected.edgeScore < 0.05 ||
        selected.sizeScore < 0.1) {
      return null;
    }

    return PupilEstimate(
      center: selected.center,
      diameterPx: diameterPx,
      confidence: confidence.clamp(0.0, 1.0),
    );
  }

  _DarkCluster? _selectBestCluster({
    required List<_LumaSample> darkSamples,
    required Point<double> contourCenter,
    required int sampleStep,
    required double maxLuma,
    required double medianLuma,
    required double boundsWidth,
    required double boundsHeight,
    required Point<double>? priorCenter,
    required double? priorDiameterPx,
  }) {
    if (darkSamples.length < 4) {
      return null;
    }

    final indexByGrid = <(int, int), _LumaSample>{};
    for (final sample in darkSamples) {
      indexByGrid[(sample.x.round(), sample.y.round())] = sample;
    }

    final visited = <(int, int)>{};
    _DarkCluster? best;
    double? bestScore;

    for (final sample in darkSamples) {
      final key = (sample.x.round(), sample.y.round());
      if (visited.contains(key)) {
        continue;
      }

      final queue = <_LumaSample>[sample];
      final clusterSamples = <_LumaSample>[];
      visited.add(key);

      while (queue.isNotEmpty) {
        final current = queue.removeLast();
        clusterSamples.add(current);

        for (var dy = -sampleStep; dy <= sampleStep; dy += sampleStep) {
          for (var dx = -sampleStep; dx <= sampleStep; dx += sampleStep) {
            if (dx == 0 && dy == 0) {
              continue;
            }
            final neighborKey = (
              current.x.round() + dx,
              current.y.round() + dy,
            );
            final neighbor = indexByGrid[neighborKey];
            if (neighbor == null || visited.contains(neighborKey)) {
              continue;
            }
            visited.add(neighborKey);
            queue.add(neighbor);
          }
        }
      }

      if (clusterSamples.length < 4) {
        continue;
      }

      final cluster = _clusterFromSamples(
        samples: clusterSamples,
        contourCenter: contourCenter,
        sampleStep: sampleStep,
        maxLuma: maxLuma,
        medianLuma: medianLuma,
        boundsWidth: boundsWidth,
        boundsHeight: boundsHeight,
        priorCenter: priorCenter,
        priorDiameterPx: priorDiameterPx,
      );
      final score =
          (cluster.darknessScore * 0.45) +
          (cluster.compactness * 0.17) +
          (cluster.centerScore * 0.14) +
          (cluster.sizeScore * 0.1) +
          (cluster.shapeScore * 0.08) +
          (cluster.edgeScore * 0.04) +
          (cluster.priorScore * 0.02);
      if (bestScore == null || score > bestScore) {
        bestScore = score;
        best = cluster;
      }
    }

    return best;
  }

  _DarkCluster _clusterFromSamples({
    required List<_LumaSample> samples,
    required Point<double> contourCenter,
    required int sampleStep,
    required double maxLuma,
    required double medianLuma,
    required double boundsWidth,
    required double boundsHeight,
    required Point<double>? priorCenter,
    required double? priorDiameterPx,
  }) {
    var weightedX = 0.0;
    var weightedY = 0.0;
    var totalWeight = 0.0;
    var minX = samples.first.x;
    var maxX = samples.first.x;
    var minY = samples.first.y;
    var maxY = samples.first.y;
    var luminanceSum = 0.0;

    for (final sample in samples) {
      final weight = (maxLuma - sample.luminance).clamp(1.0, 255.0);
      weightedX += sample.x * weight;
      weightedY += sample.y * weight;
      totalWeight += weight;
      luminanceSum += sample.luminance;
      if (sample.x < minX) minX = sample.x;
      if (sample.x > maxX) maxX = sample.x;
      if (sample.y < minY) minY = sample.y;
      if (sample.y > maxY) maxY = sample.y;
    }

    final center = Point<double>(
      weightedX / totalWeight,
      weightedY / totalWeight,
    );
    final width = (maxX - minX) + sampleStep;
    final height = (maxY - minY) + sampleStep;
    final boundingArea = max(width * height, 1.0);
    final sampleArea = samples.length * sampleStep * sampleStep;
    final compactness = (sampleArea / boundingArea).clamp(0.0, 1.0);
    final averageLuma = luminanceSum / samples.length;
    final darknessScore = ((maxLuma - averageLuma) / 255.0).clamp(0.0, 1.0);
    final centerDistance = _distance(center, contourCenter);
    final referenceSize = max(max(width, height), 1.0);
    final centerScore = (1 - (centerDistance / referenceSize / 1.8)).clamp(
      0.0,
      1.0,
    );
    final estimatedDiameterPx = sqrt((sampleArea / pi)) * 2;
    final expectedMin = max(boundsHeight * 0.12, 3.0);
    final expectedMax = max(boundsHeight * 0.85, expectedMin + 2);
    final sizeScoreByEye = _boundedScore(
      value: estimatedDiameterPx,
      minValue: expectedMin,
      maxValue: expectedMax,
    );
    final sizeScoreByPrior = priorDiameterPx == null || priorDiameterPx <= 0
        ? 1.0
        : (1 -
                  ((estimatedDiameterPx - priorDiameterPx).abs() /
                      max(priorDiameterPx * 1.25, 1.0)))
              .clamp(0.0, 1.0);
    final sizeScore = (sizeScoreByEye * 0.7) + (sizeScoreByPrior * 0.3);
    final priorScore = priorCenter == null
        ? 0.5
        : (1 -
                  (_distance(center, priorCenter) /
                      max(priorDiameterPx ?? (boundsWidth * 0.2), 4.0) /
                      2.4))
              .clamp(0.0, 1.0);
    final contrastScore = ((medianLuma - averageLuma) / 64.0).clamp(0.0, 1.0);
    final aspectRatio = width >= height
        ? (height / max(width, 1.0))
        : (width / max(height, 1.0));
    final shapeScore = ((aspectRatio - 0.3) / 0.7).clamp(0.0, 1.0);
    final contourHalfWidth = max(boundsWidth / 2, 1.0);
    final contourHalfHeight = max(boundsHeight / 2, 1.0);
    final normalizedX = ((center.x - contourCenter.x).abs() / contourHalfWidth)
        .clamp(0.0, 1.0);
    final normalizedY = ((center.y - contourCenter.y).abs() / contourHalfHeight)
        .clamp(0.0, 1.0);
    final edgeProximity = max(normalizedX, normalizedY);
    final edgeScore = (1 - edgeProximity).clamp(0.0, 1.0);

    return _DarkCluster(
      samples: samples,
      center: center,
      compactness: compactness,
      darknessScore: ((darknessScore * 0.7) + (contrastScore * 0.3)).clamp(
        0.0,
        1.0,
      ),
      centerScore: centerScore,
      sizeScore: sizeScore,
      shapeScore: shapeScore,
      edgeScore: edgeScore,
      priorScore: priorScore,
    );
  }

  Point<double> _centroid(List<Point<double>> points) {
    var sumX = 0.0;
    var sumY = 0.0;
    for (final point in points) {
      sumX += point.x;
      sumY += point.y;
    }
    return Point<double>(sumX / points.length, sumY / points.length);
  }

  double _percentile(List<double> values, double percentile) {
    if (values.isEmpty) {
      return 0;
    }
    final index = (values.length - 1) * percentile;
    final lower = index.floor();
    final upper = index.ceil();
    if (lower == upper) {
      return values[lower];
    }
    final fraction = index - lower;
    return values[lower] + ((values[upper] - values[lower]) * fraction);
  }

  double _distance(Point<double> a, Point<double> b) {
    final dx = a.x - b.x;
    final dy = a.y - b.y;
    return sqrt((dx * dx) + (dy * dy));
  }

  double _boundedScore({
    required double value,
    required double minValue,
    required double maxValue,
  }) {
    if (value >= minValue && value <= maxValue) {
      return 1.0;
    }
    if (value < minValue) {
      return (1 - ((minValue - value) / max(minValue, 1.0))).clamp(0.0, 1.0);
    }
    return (1 - ((value - maxValue) / max(maxValue, 1.0))).clamp(0.0, 1.0);
  }

  bool _pointInPolygon(double x, double y, List<Point<double>> polygon) {
    var inside = false;
    var j = polygon.length - 1;
    for (var i = 0; i < polygon.length; i++) {
      final xi = polygon[i].x;
      final yi = polygon[i].y;
      final xj = polygon[j].x;
      final yj = polygon[j].y;
      final intersects =
          ((yi > y) != (yj > y)) &&
          (x <
              ((xj - xi) * (y - yi) / ((yj - yi) == 0 ? 1e-6 : (yj - yi)) +
                  xi));
      if (intersects) {
        inside = !inside;
      }
      j = i;
    }
    return inside;
  }
}

class PupilEstimate {
  const PupilEstimate({
    required this.center,
    required this.diameterPx,
    required this.confidence,
  });

  final Point<double> center;
  final double diameterPx;
  final double confidence;
}

class _LumaSample {
  const _LumaSample(this.x, this.y, this.luminance);

  final double x;
  final double y;
  final double luminance;
}

class _DarkCluster {
  const _DarkCluster({
    required this.samples,
    required this.center,
    required this.compactness,
    required this.darknessScore,
    required this.centerScore,
    required this.sizeScore,
    required this.shapeScore,
    required this.edgeScore,
    required this.priorScore,
  });

  final List<_LumaSample> samples;
  final Point<double> center;
  final double compactness;
  final double darknessScore;
  final double centerScore;
  final double sizeScore;
  final double shapeScore;
  final double edgeScore;
  final double priorScore;
}
