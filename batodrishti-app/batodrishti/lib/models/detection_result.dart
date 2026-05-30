import 'dart:ui';

class DetectionResult {
  const DetectionResult({
    required this.id,
    required this.confidence,
    required this.boundingBox,
  });

  final String id;
  final double confidence;
  final Rect boundingBox;

  String get severity {
    if (confidence >= 0.85) return 'Severe';
    if (confidence >= 0.65) return 'Moderate';
    return 'Minor';
  }
}
