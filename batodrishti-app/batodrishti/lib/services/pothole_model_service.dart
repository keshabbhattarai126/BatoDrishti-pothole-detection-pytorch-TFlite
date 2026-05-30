import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/detection_result.dart';

class PotholeModelService {
  Interpreter? _interpreter;
  List<int> _inputShape = const [];
  List<int> _outputShape = const [];
  bool get isLoaded => _interpreter != null;

  Future<void> load() async {
    if (_interpreter != null) return;
    final options = InterpreterOptions()
      ..threads = 2
      ..useNnApiForAndroid = true;
    _interpreter = await Interpreter.fromAsset(
      'assets/models/best_float32.tflite',
      options: options,
    );
    _inputShape = _interpreter!.getInputTensor(0).shape;
    _outputShape = _interpreter!.getOutputTensor(0).shape;
  }

  Future<List<DetectionResult>> detect(CameraImage cameraImage) async {
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw Exception('TFLite model is not loaded.');
    }

    final inputHeight = _inputShape.length > 2 ? _inputShape[1] : 640;
    final inputWidth = _inputShape.length > 2 ? _inputShape[2] : 640;
    final rgb = _cameraImageToImage(cameraImage);
    final resized = img.copyResize(rgb, width: inputWidth, height: inputHeight);
    final inputLength = inputWidth * inputHeight * 3;
    final inputFlat = List<double>.filled(inputLength, 0);

    var offset = 0;
    for (var y = 0; y < inputHeight; y++) {
      for (var x = 0; x < inputWidth; x++) {
        final pixel = resized.getPixel(x, y);
        inputFlat[offset++] = pixel.r / 255.0;
        inputFlat[offset++] = pixel.g / 255.0;
        inputFlat[offset++] = pixel.b / 255.0;
      }
    }

    final outputLength = _outputShape.fold<int>(
      1,
      (value, size) => value * size,
    );
    final input = inputFlat.reshape(_inputShape);
    final output = List<double>.filled(outputLength, 0).reshape(_outputShape);
    interpreter.run(input, output);
    return _parseYoloOutput(_flattenOutput(output), _outputShape);
  }

  Float32List _flattenOutput(Object output) {
    final values = <double>[];

    void collect(Object value) {
      if (value is num) {
        values.add(value.toDouble());
        return;
      }
      if (value is Iterable) {
        for (final item in value) {
          collect(item as Object);
        }
      }
    }

    collect(output);
    return Float32List.fromList(values);
  }

  List<DetectionResult> _parseYoloOutput(Float32List output, List<int> shape) {
    if (shape.length < 3) return const [];

    final first = shape[1];
    final second = shape[2];
    final transposed = first <= 16;
    final attributes = transposed ? first : second;
    final boxes = transposed ? second : first;
    final results = <DetectionResult>[];

    double valueAt(int box, int attribute) {
      if (transposed) {
        return output[attribute * boxes + box];
      }
      return output[box * attributes + attribute];
    }

    for (var i = 0; i < boxes; i++) {
      final confidence = attributes > 4 ? valueAt(i, 4) : 0.0;
      if (confidence < 0.5) continue;

      final rawCx = valueAt(i, 0);
      final rawCy = valueAt(i, 1);
      final rawW = valueAt(i, 2);
      final rawH = valueAt(i, 3);
      final normalized =
          rawCx <= 1.5 && rawCy <= 1.5 && rawW <= 1.5 && rawH <= 1.5;
      final divisor = normalized ? 1.0 : 640.0;
      final cx = (rawCx / divisor).clamp(0.0, 1.0);
      final cy = (rawCy / divisor).clamp(0.0, 1.0);
      final w = (rawW / divisor).clamp(0.0, 1.0);
      final h = (rawH / divisor).clamp(0.0, 1.0);
      final rect = Rect.fromLTWH(max(0, cx - w / 2), max(0, cy - h / 2), w, h);
      results.add(
        DetectionResult(
          id: const Uuid().v4(),
          confidence: confidence,
          boundingBox: rect,
        ),
      );
    }

    results.sort((a, b) => b.confidence.compareTo(a.confidence));
    return results.take(3).toList();
  }

  img.Image _cameraImageToImage(CameraImage image) {
    if (image.format.group == ImageFormatGroup.bgra8888) {
      return img.Image.fromBytes(
        width: image.width,
        height: image.height,
        bytes: image.planes.first.bytes.buffer,
        order: img.ChannelOrder.bgra,
      );
    }

    if (image.format.group == ImageFormatGroup.nv21 &&
        image.planes.isNotEmpty) {
      return _nv21ToImage(image);
    }

    final out = img.Image(width: image.width, height: image.height);
    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        final yIndex = y * yPlane.bytesPerRow + x;
        final uvIndex =
            (y ~/ 2) * uPlane.bytesPerRow +
            (x ~/ 2) * (uPlane.bytesPerPixel ?? 1);
        final yValue = yPlane.bytes[yIndex];
        final uValue = uPlane.bytes[uvIndex];
        final vValue = vPlane.bytes[uvIndex];

        final r = (yValue + 1.402 * (vValue - 128)).round().clamp(0, 255);
        final g =
            (yValue - 0.344136 * (uValue - 128) - 0.714136 * (vValue - 128))
                .round()
                .clamp(0, 255);
        final b = (yValue + 1.772 * (uValue - 128)).round().clamp(0, 255);
        out.setPixelRgb(x, y, r, g, b);
      }
    }
    return out;
  }

  img.Image _nv21ToImage(CameraImage image) {
    final out = img.Image(width: image.width, height: image.height);
    final bytes = image.planes.first.bytes;
    final frameSize = image.width * image.height;

    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        final yValue = bytes[y * image.width + x];
        final uvIndex = frameSize + (y >> 1) * image.width + (x & ~1);
        final vValue = bytes[uvIndex];
        final uValue = bytes[uvIndex + 1];
        final r = (yValue + 1.402 * (vValue - 128)).round().clamp(0, 255);
        final g =
            (yValue - 0.344136 * (uValue - 128) - 0.714136 * (vValue - 128))
                .round()
                .clamp(0, 255);
        final b = (yValue + 1.772 * (uValue - 128)).round().clamp(0, 255);
        out.setPixelRgb(x, y, r, g, b);
      }
    }
    return out;
  }

  void close() {
    _interpreter?.close();
    _interpreter = null;
  }
}
