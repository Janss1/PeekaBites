import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_litert/flutter_litert.dart';

/// One raw label returned by the on-device food classifier.
class FoodPrediction {
  const FoodPrediction({required this.label, required this.confidence});

  final String label;

  /// Probability in the range 0..1.
  final double confidence;

  @override
  String toString() => 'FoodPrediction($label, $confidence)';
}

class FoodClassifierException implements Exception {
  const FoodClassifierException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Classifies one photo as a single food label.
///
/// Implementations must never return more than [limit] predictions and must
/// order them from most to least confident.
abstract class FoodClassifier {
  Future<List<FoodPrediction>> classify(Uint8List imageBytes, {int limit = 5});

  Future<void> close();
}

/// Runs the bundled AIY Food V1 quantized model fully on the device.
///
/// The interpreter is created lazily so importing this class (for example in
/// widget tests) never loads the native runtime or the 21 MB model.
class LiteRtFoodClassifier implements FoodClassifier {
  LiteRtFoodClassifier({
    this.modelAsset = defaultModelAsset,
    this.labelsAsset = defaultLabelsAsset,
    Future<Uint8List> Function(String assetPath)? modelLoader,
    Future<String> Function(String assetPath)? labelsLoader,
  }) : _modelLoader = modelLoader ?? _loadAssetBytes,
       _labelsLoader = labelsLoader ?? rootBundle.loadString;

  static const defaultModelAsset = 'assets/models/food_classifier.tflite';
  static const defaultLabelsAsset = 'assets/models/food_labels.txt';

  final String modelAsset;
  final String labelsAsset;
  final Future<Uint8List> Function(String assetPath) _modelLoader;
  final Future<String> Function(String assetPath) _labelsLoader;

  Interpreter? _interpreter;
  Float64List? _scores;
  List<String> _labels = const <String>[];
  int _inputSize = 0;
  int _outputSize = 0;

  static Future<Uint8List> _loadAssetBytes(String assetPath) async {
    final data = await rootBundle.load(assetPath);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  Future<void> _ensureLoaded() async {
    if (_interpreter != null) return;

    final rawLabels = await _labelsLoader(labelsAsset);
    final labels = rawLabels
        .split(RegExp(r'\r?\n'))
        .map((label) => label.trim())
        .where((label) => label.isNotEmpty)
        .toList(growable: false);

    final modelBytes = await _modelLoader(modelAsset);
    final interpreter = Interpreter.fromBuffer(modelBytes);

    try {
      final input = interpreter.getInputTensor(0);
      final inputShape = input.shape;
      if (input.type != TensorType.uint8 ||
          inputShape.length != 4 ||
          inputShape[0] != 1 ||
          inputShape[1] != inputShape[2] ||
          inputShape[3] != 3) {
        throw FoodClassifierException(
          'Unsupported food model input: ${input.type} $inputShape.',
        );
      }

      final output = interpreter.getOutputTensor(0);
      final outputSize = output.numElements();
      if (outputSize != labels.length) {
        throw FoodClassifierException(
          'The food model returns $outputSize classes but '
          '${labels.length} labels were found.',
        );
      }

      _labels = labels;
      _interpreter = interpreter;
      _inputSize = inputShape[1];
      _outputSize = outputSize;
      _scores = Float64List(outputSize);
    } catch (error) {
      interpreter.close();
      if (error is FoodClassifierException) rethrow;
      throw FoodClassifierException(
        'The food model could not be loaded: $error',
      );
    }
  }

  @override
  Future<List<FoodPrediction>> classify(
    Uint8List imageBytes, {
    int limit = 5,
  }) async {
    if (limit <= 0 || imageBytes.isEmpty) return const <FoodPrediction>[];
    await _ensureLoaded();

    final interpreter = _interpreter!;
    final input = await _preprocess(imageBytes, _inputSize);
    final output = Uint8List(_outputSize);
    try {
      interpreter.run(input, output);
    } on Object catch (error) {
      throw FoodClassifierException('On-device food analysis failed: $error');
    }

    final params = interpreter.getOutputTensor(0).params;
    final scores = _scores!;
    for (var index = 0; index < _outputSize; index++) {
      scores[index] = (output[index] - params.zeroPoint) * params.scale;
    }

    final indices = List<int>.generate(_outputSize, (index) => index)
      ..sort((a, b) => scores[b].compareTo(scores[a]));

    final predictions = <FoodPrediction>[];
    for (final index in indices) {
      final label = _labels[index];
      if (label.toLowerCase().contains('background')) continue;
      final confidence = scores[index].clamp(0.0, 1.0);
      if (confidence <= 0) continue;
      predictions.add(FoodPrediction(label: label, confidence: confidence));
      if (predictions.length >= limit) break;
    }
    return predictions;
  }

  /// Center-crops the photo to a square and scales it to the model input.
  ///
  /// The model input tensor is uint8 with scale 1/128 and zero point 128,
  /// which maps raw RGB bytes directly to the [-1, 1] range the model expects.
  Future<Uint8List> _preprocess(Uint8List bytes, int size) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    try {
      final side = math.min(image.width, image.height).toDouble();
      final source = ui.Rect.fromLTWH(
        (image.width - side) / 2,
        (image.height - side) / 2,
        side,
        side,
      );
      final destination = ui.Rect.fromLTWH(
        0,
        0,
        size.toDouble(),
        size.toDouble(),
      );
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawImageRect(
        image,
        source,
        destination,
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
      final picture = recorder.endRecording();
      final resized = await picture.toImage(size, size);
      picture.dispose();
      try {
        final data = await resized.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        if (data == null) {
          throw const FoodClassifierException(
            'The selected photo could not be prepared for analysis.',
          );
        }
        final rgba = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        final rgb = Uint8List(size * size * 3);
        for (var offset = 0, target = 0; offset < rgba.length; offset += 4) {
          rgb[target++] = rgba[offset];
          rgb[target++] = rgba[offset + 1];
          rgb[target++] = rgba[offset + 2];
        }
        return rgb;
      } finally {
        resized.dispose();
      }
    } finally {
      image.dispose();
      codec.dispose();
    }
  }

  @override
  Future<void> close() async {
    _interpreter?.close();
    _interpreter = null;
    _scores = null;
  }
}
