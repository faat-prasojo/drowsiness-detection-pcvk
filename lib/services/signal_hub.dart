import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../models.dart';

/// Mengalirkan rasio mata dari salah satu sumber: kamera (LIVE),
/// rekaman ECR (REPLAY), atau sinyal sintetis (SIM).
///
/// UI tidak tahu dari mana angkanya datang — cukup menerima [onRatio].
class SignalHub {
  SignalHub({required this.onRatio, this.replayAsset = 'assets/replay.csv'});

  /// (rasio, delta detik). rasio null = wajah tidak terdeteksi.
  final void Function(double? ratio, double dt) onRatio;
  final String replayAsset;

  CameraController? camera;
  FaceDetector? _detector;
  InputImageRotation? _rotation;
  Timer? _timer;
  bool _busy = false;
  String? error;

  static bool get liveSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> start(Mode mode) async {
    await stop();
    error = null;
    switch (mode) {
      case Mode.live:
        await _startCamera();
      case Mode.replay:
        await _startReplay();
      case Mode.sim:
        _startSim();
    }
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    if (camera != null) {
      try {
        if (camera!.value.isStreamingImages) await camera!.stopImageStream();
      } catch (_) {}
      await camera!.dispose();
      camera = null;
    }
    _detector?.close();
    _detector = null;
  }

  Future<void> dispose() => stop();

  // ── LIVE ────────────────────────────────────────────────
  Future<void> _startCamera() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) throw 'kamera tidak ditemukan';
      final cam = cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cams.first,
      );
      final ctrl = CameraController(
        cam,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await ctrl.initialize();
      _rotation = InputImageRotationValue.fromRawValue(cam.sensorOrientation);
      _detector = FaceDetector(
        options: FaceDetectorOptions(
          enableContours: true,
          enableClassification: true,
          performanceMode: FaceDetectorMode.fast,
        ),
      );
      await ctrl.startImageStream(_onFrame);
      camera = ctrl;
    } catch (e) {
      error = '$e';
    }
  }

  Future<void> _onFrame(CameraImage image) async {
    if (_busy || _detector == null || _rotation == null) return;
    _busy = true;
    try {
      final input = InputImage.fromBytes(
        bytes: _toNv21(image),
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: _rotation!,
          format: InputImageFormat.nv21,
          bytesPerRow: image.planes.first.bytesPerRow,
        ),
      );
      final faces = await _detector!.processImage(input);
      if (faces.isEmpty) {
        onRatio(null, 0);
      } else {
        final biggest = faces.reduce((a, b) =>
            a.boundingBox.width * a.boundingBox.height >=
                    b.boundingBox.width * b.boundingBox.height
                ? a
                : b);
        onRatio(_eyeRatio(biggest), 1 / 30);
      }
    } catch (_) {
      // frame rusak, lewati
    } finally {
      _busy = false;
    }
  }

  double? _eyeRatio(Face face) {
    final left = face.contours[FaceContourType.leftEye]?.points;
    final right = face.contours[FaceContourType.rightEye]?.points;
    if (left == null || right == null || left.length < 3 || right.length < 3) {
      final p = face.leftEyeOpenProbability;
      final q = face.rightEyeOpenProbability;
      if (p == null && q == null) return null;
      return ((p ?? q!) + (q ?? p!)) / 2;
    }
    return (_spread(left) + _spread(right)) / 2;
  }

  double _spread(List<dynamic> points) {
    var minX = 1e9, maxX = -1e9, minY = 1e9, maxY = -1e9;
    for (final p in points) {
      minX = math.min(minX, p.x.toDouble());
      maxX = math.max(maxX, p.x.toDouble());
      minY = math.min(minY, p.y.toDouble());
      maxY = math.max(maxY, p.y.toDouble());
    }
    final width = math.max(maxX - minX, 1.0);
    return (maxY - minY) / width;
  }

  Uint8List _toNv21(CameraImage image) {
    final w = image.width, h = image.height;
    final out = Uint8List(w * h * 3 ~/ 2);
    out.setRange(0, w * h, image.planes[0].bytes);
    var pos = w * h;
    final u = image.planes[1];
    final v = image.planes[2];
    final stride = u.bytesPerRow;
    final step = u.bytesPerPixel ?? 1;
    for (var row = 0; row < h ~/ 2; row++) {
      for (var col = 0; col < w ~/ 2; col++) {
        final i = row * stride + col * step;
        out[pos++] = v.bytes[i];
        out[pos++] = u.bytes[i];
      }
    }
    return out;
  }

  // ── REPLAY ──────────────────────────────────────────────
  Future<void> _startReplay() async {
    final raw = await rootBundle.loadString(replayAsset);
    final values = <double>[];
    for (final line in raw.split('\n').skip(1)) {
      final cells = line.trim().split(',');
      if (cells.length < 2) continue;
      final v = double.tryParse(cells[1]);
      if (v != null) values.add(v);
    }
    if (values.isEmpty) return;
    var i = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      onRatio(values[i % values.length], 0.1);
      i++;
    });
  }

  // ── SIM ─────────────────────────────────────────────────
  void _startSim() {
    final t0 = DateTime.now();
    _timer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      final t = DateTime.now().difference(t0).inMilliseconds / 1000.0;
      final phase = t % 26;
      final double v;
      if (phase > 22 && phase < 25.6) {
        v = 0.16; // penutupan panjang -> alarm
      } else if (phase % 4 < 0.18) {
        v = 0.22; // kedipan
      } else {
        v = 0.40 + 0.010 * math.sin(t * 2.1);
      }
      onRatio(v, 1 / 30);
    });
  }
}
