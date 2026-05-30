import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/detection_result.dart';
import '../models/pothole_detection.dart';
import '../models/task_model.dart';
import '../services/firebase_service.dart';
import '../services/location_service.dart';
import '../services/pothole_model_service.dart';

class CameraSessionScreen extends StatefulWidget {
  const CameraSessionScreen({super.key, required this.task});

  final TaskModel task;

  @override
  State<CameraSessionScreen> createState() => _CameraSessionScreenState();
}

class _CameraSessionScreenState extends State<CameraSessionScreen> {
  static const _inferenceInterval = Duration(milliseconds: 1500);
  static const _firebaseCooldown = Duration(seconds: 12);
  static const _firebaseDistanceMeters = 8.0;
  static const _minimumSavedConfidence = 0.65;

  final _model = PotholeModelService();
  final _location = LocationService();
  CameraController? _controller;
  Position? _position;
  List<DetectionResult> _detections = const [];
  Timer? _locationTimer;
  DateTime _lastInference = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastFirebaseWrite = DateTime.fromMillisecondsSinceEpoch(0);
  Position? _lastSavedPosition;
  bool _processing = false;
  bool _ready = false;
  bool _modelReady = false;
  String? _error;
  String? _modelWarning;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw Exception('No camera found on this device.');
      final backCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        backCamera,
        ResolutionPreset.low,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await controller.initialize();
      await _updateLocation();
      await _loadModelIfAvailable();
      await controller.startImageStream(_processFrame);
      _locationTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => _updateLocation(),
      );
      setState(() {
        _controller = controller;
        _ready = true;
      });
    } catch (exception) {
      setState(
        () => _error = exception.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<void> _loadModelIfAvailable() async {
    try {
      await _model.load();
      _modelReady = true;
      _modelWarning = null;
    } catch (exception) {
      _modelReady = false;
      _modelWarning =
          'Model unavailable. Add assets/models/best_float32.tflite to enable AI detection.';
    }
  }

  Future<void> _updateLocation() async {
    try {
      final position = await _location.currentPosition();
      if (mounted) setState(() => _position = position);
    } catch (exception) {
      if (mounted) {
        setState(
          () => _error = exception.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }

  Future<void> _processFrame(CameraImage image) async {
    if (!_modelReady) return;
    if (_processing) return;
    final now = DateTime.now();
    if (now.difference(_lastInference) < _inferenceInterval) return;

    _processing = true;
    _lastInference = now;
    try {
      final detections = await _model.detect(image);
      if (!mounted) return;
      setState(() => _detections = detections);
      if (detections.isNotEmpty && _position != null) {
        await _saveStrongestDetection(detections, _position!);
      }
    } catch (exception) {
      if (mounted) {
        setState(() {
          _detections = const [];
          _modelWarning =
              'AI inference warning: ${exception.toString().replaceFirst('Exception: ', '')}';
        });
      }
    } finally {
      _processing = false;
    }
  }

  Future<void> _saveStrongestDetection(
    List<DetectionResult> detections,
    Position position,
  ) async {
    final strongest = detections.first;
    if (strongest.confidence < _minimumSavedConfidence) return;

    final now = DateTime.now();
    final distanceFromLast = _lastSavedPosition == null
        ? double.infinity
        : Geolocator.distanceBetween(
            _lastSavedPosition!.latitude,
            _lastSavedPosition!.longitude,
            position.latitude,
            position.longitude,
          );

    final canWriteByTime =
        now.difference(_lastFirebaseWrite) >= _firebaseCooldown;
    final canWriteByDistance = distanceFromLast >= _firebaseDistanceMeters;
    if (!canWriteByTime && !canWriteByDistance) return;

    final firebase = context.read<FirebaseService>();
    final report = _dispatchReport(strongest, position);
    await firebase.saveDetection(
      PotholeDetection(
        id: strongest.id,
        taskId: widget.task.id,
        confidence: strongest.confidence,
        dispatchReport: report,
        severity: strongest.severity,
        latitude: position.latitude,
        longitude: position.longitude,
        reported: now,
        resolved: false,
      ),
    );
    _lastFirebaseWrite = now;
    _lastSavedPosition = position;
  }

  String _dispatchReport(DetectionResult detection, Position position) {
    final stamp = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
    return 'Maintenance dispatch required for ${detection.severity.toLowerCase()} pothole '
        'on ${widget.task.routeName}. Confidence ${(detection.confidence * 100).toStringAsFixed(0)}%. '
        'Coordinates: ${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}. '
        'Reported at $stamp.';
  }

  Future<void> _endSession() async {
    final firebase = context.read<FirebaseService>();
    final controller = _controller;
    if (controller != null && controller.value.isStreamingImages) {
      await controller.stopImageStream();
    }
    await firebase.updateTaskStatus(widget.task.id, TaskStatus.completed);
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    final controller = _controller;
    if (controller != null) {
      if (controller.value.isStreamingImages) {
        controller.stopImageStream().catchError((_) {});
      }
      controller.dispose();
    }
    _model.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: _error != null
                  ? _CameraError(message: _error!)
                  : !_ready || controller == null
                  ? const Center(child: CircularProgressIndicator())
                  : CameraPreview(controller),
            ),
            if (_ready)
              Positioned.fill(child: DetectionOverlay(detections: _detections)),
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: _Hud(
                task: widget.task,
                position: _position,
                detectionCount: _detections.length,
                processing: _processing,
                modelReady: _modelReady,
                modelWarning: _modelWarning,
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _endSession,
                icon: const Icon(Icons.stop_circle_outlined),
                label: const Text('End task'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hud extends StatelessWidget {
  const _Hud({
    required this.task,
    required this.position,
    required this.detectionCount,
    required this.processing,
    required this.modelReady,
    required this.modelWarning,
  });

  final TaskModel task;
  final Position? position;
  final int detectionCount;
  final bool processing;
  final bool modelReady;
  final String? modelWarning;

  @override
  Widget build(BuildContext context) {
    final textColor = Colors.white;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              task.routeName,
              style: TextStyle(
                color: textColor,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              position == null
                  ? 'GPS: acquiring...'
                  : 'GPS: ${position!.latitude.toStringAsFixed(6)}, ${position!.longitude.toStringAsFixed(6)}',
              style: TextStyle(color: textColor),
            ),
            Text(
              'Detections: $detectionCount • ${modelReady ? (processing ? 'Scanning' : 'Ready') : 'Camera only'}',
              style: TextStyle(color: textColor),
            ),
            if (modelWarning != null) ...[
              const SizedBox(height: 6),
              Text(
                modelWarning!,
                style: const TextStyle(color: Color(0xffffd166)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class DetectionOverlay extends StatelessWidget {
  const DetectionOverlay({super.key, required this.detections});

  final List<DetectionResult> detections;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _DetectionPainter(detections));
  }
}

class _DetectionPainter extends CustomPainter {
  const _DetectionPainter(this.detections);

  final List<DetectionResult> detections;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.redAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final labelPaint = Paint()..color = Colors.redAccent.withValues(alpha: 0.8);
    final textStyle = const TextStyle(
      color: Colors.white,
      fontSize: 13,
      fontWeight: FontWeight.w700,
    );

    for (final detection in detections) {
      final rect = Rect.fromLTWH(
        detection.boundingBox.left * size.width,
        detection.boundingBox.top * size.height,
        detection.boundingBox.width * size.width,
        detection.boundingBox.height * size.height,
      );
      canvas.drawRect(rect, paint);
      final label =
          '${detection.severity} ${(detection.confidence * 100).toStringAsFixed(0)}%';
      final painter = TextPainter(
        text: TextSpan(text: label, style: textStyle),
      )..layout();
      final labelRect = Rect.fromLTWH(
        rect.left,
        rect.top - 24 < 0 ? rect.top : rect.top - 24,
        painter.width + 12,
        22,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(labelRect, const Radius.circular(4)),
        labelPaint,
      );
      painter.paint(canvas, labelRect.topLeft + const Offset(6, 3));
    }
  }

  @override
  bool shouldRepaint(covariant _DetectionPainter oldDelegate) {
    return oldDelegate.detections != detections;
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
      ),
    );
  }
}
