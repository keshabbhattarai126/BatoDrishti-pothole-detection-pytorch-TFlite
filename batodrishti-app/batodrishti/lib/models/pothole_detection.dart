class PotholeDetection {
  const PotholeDetection({
    required this.id,
    required this.taskId,
    required this.confidence,
    required this.dispatchReport,
    required this.severity,
    required this.latitude,
    required this.longitude,
    required this.reported,
    required this.resolved,
  });

  final String id;
  final String taskId;
  final double confidence;
  final String dispatchReport;
  final String severity;
  final double latitude;
  final double longitude;
  final DateTime reported;
  final bool resolved;

  Map<String, Object?> toMap() {
    return {
      'task_id': taskId,
      'confidence': confidence,
      'dispatch_report': dispatchReport,
      'severity': severity,
      'latitude': latitude,
      'longitude': longitude,
      'reported': reported.millisecondsSinceEpoch,
      'resolved': resolved,
    };
  }
}
