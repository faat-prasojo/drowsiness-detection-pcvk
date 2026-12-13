import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../models.dart';

/// Mengalirkan pembacaan multimodal dari salah satu sumber: kamera (LIVE),
/// rekaman (REPLAY), atau sinyal sintetis (SIM).
///
/// UI tidak tahu dari mana angkanya datang — cukup menerima [onReading].
class SignalHub {
  SignalHub({required this.onReading, this.replayAsset = 'assets/replay.csv'});

  final void Function(Reading reading) onReading;
  final String replayAsset;

  CameraController? camera;
  FaceDetector? _detector;
  InputImageRotation? _rotation;
  Timer? _timer;
  bool _busy = false;
  String? error;

  /// Diagnostik: berapa frame punya wajah, berapa yang tanpa data mata.
  int facesSeen = 0;
  int noEye = 0;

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
          enableLandmarks: true,
          enableClassification: true,
          minFaceSize: 0.15,
          // Accurate: kontur dan probabilitas mata lebih andal; fast sering
          // mengembalikan kontur kosong sehingga ECR tidak pernah terisi.
          performanceMode: FaceDetectorMode.accurate,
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
        onReading(const Reading(dt: 1 / 30));
      } else {
        facesSeen++;
        final biggest = faces.reduce(
          (a, b) =>
              a.boundingBox.width * a.boundingBox.height >=
                  b.boundingBox.width * b.boundingBox.height
              ? a
              : b,
        );
        final ecr = _eyeRatio(biggest);
        if (ecr == null) noEye++;
        final p = biggest.leftEyeOpenProbability;
        final q = biggest.rightEyeOpenProbability;
        onReading(
          Reading(
            ecr: ecr,
            mar: _mouthRatio(biggest),
            pitch: biggest.headEulerAngleX,
            eyeProb: p != null || q != null,
            dt: 1 / 30,
          ),
        );
      }
    } catch (e) {
      // frame rusak / konversi gagal: catat sekali supaya kelihatan di layar
      error ??= 'frame: $e';
    } finally {
      _busy = false;
    }
  }

  /// Rasio kelopak. Prioritas: probabilitas mata terbuka dari ML Kit, karena
  /// kontur mata sering menempel di kelopak dan membuat "buka lebar" terbaca
  /// sempit. Kontur hanya dipakai kalau probabilitas tidak tersedia.
  double? _eyeRatio(Face face) {
    final p = face.leftEyeOpenProbability;
    final q = face.rightEyeOpenProbability;
    if (p != null || q != null) {
      return ((p ?? q!) + (q ?? p!)) / 2;
    }
    final left = face.contours[FaceContourType.leftEye]?.points;
    final right = face.contours[FaceContourType.rightEye]?.points;
    if (left == null || right == null || left.length < 3 || right.length < 3) {
      return null;
    }
    return (_spread(left) + _spread(right)) / 2;
  }

  /// Rasio bukaan mulut: jarak vertikal bibir atas–bawah ÷ lebar mulut.
  ///
  /// ML Kit hanya memberi kontur tepi atas bibir atas dan tepi bawah bibir
  /// bawah (tanpa titik sudut mulut), jadi lebar diambil dari rentang-x
  /// keempat kontur bibir. Nilai dasarnya dibuang oleh kalibrasi per pengguna.
  double? _mouthRatio(Face face) {
    final top = face.contours[FaceContourType.upperLipTop]?.points;
    final bottom = face.contours[FaceContourType.lowerLipBottom]?.points;
    final upIn = face.contours[FaceContourType.upperLipBottom]?.points;
    final lowIn = face.contours[FaceContourType.lowerLipTop]?.points;
    if (top == null || bottom == null || top.length < 3 || bottom.length < 3) {
      return null;
    }
    var minX = 1e9, maxX = -1e9;
    var topY = 0.0, bottomY = 0.0;
    for (final p in top) {
      minX = math.min(minX, p.x.toDouble());
      maxX = math.max(maxX, p.x.toDouble());
      topY += p.y.toDouble();
    }
    for (final p in bottom) {
      minX = math.min(minX, p.x.toDouble());
      maxX = math.max(maxX, p.x.toDouble());
      bottomY += p.y.toDouble();
    }
    for (final p in [...?upIn, ...?lowIn]) {
      minX = math.min(minX, p.x.toDouble());
      maxX = math.max(maxX, p.x.toDouble());
    }
    final width = math.max(maxX - minX, 1.0);
    return ((bottomY / bottom.length) - (topY / top.length)) / width;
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
    final y = image.planes[0];
    final out = Uint8List(w * h * 3 ~/ 2);
    // Baris demi baris: bytesPerRow sering lebih besar dari lebar.
    for (var r = 0; r < h; r++) {
      final src = r * y.bytesPerRow;
      final n = math.min(w, y.bytes.length - src);
      if (n <= 0) break;
      out.setRange(r * w, r * w + n, y.bytes, src);
    }
    if (image.planes.length < 3) {
      // Bi-planar (NV12): salin UV berurutan apa adanya.
      if (image.planes.length == 2) {
        final uv = image.planes[1];
        final take = math.min(uv.bytes.length, w * h ~/ 2);
        out.setRange(w * h, w * h + take, uv.bytes);
      }
      return out;
    }
    var pos = w * h;
    final u = image.planes[1];
    final v = image.planes[2];
    final rowStride = u.bytesPerRow;
    final pixStride = u.bytesPerPixel ?? 1;
    final limit = math.min(u.bytes.length, v.bytes.length);
    for (var row = 0; row < h ~/ 2 && pos < out.length - 1; row++) {
      final base = row * rowStride;
      for (var col = 0; col < w ~/ 2; col++) {
        final i = base + col * pixStride;
        if (i >= limit) break;
        out[pos++] = v.bytes[i];
        out[pos++] = u.bytes[i];
      }
    }
    return out;
  }

  // ── REPLAY ──────────────────────────────────────────────
  /// CSV: `t,ecr` atau `t,ecr,mar,pitch`. Kolom kosong = sinyal tidak ada.
  Future<void> _startReplay() async {
    try {
      final raw = await rootBundle.loadString(replayAsset);
      final rows = <Reading>[];
      for (final line in raw.split('\n').skip(1)) {
        final cells = line.trim().split(',');
        if (cells.length < 2) continue;
        final ecr = double.tryParse(cells[1].trim());
        if (ecr == null) continue;
        rows.add(
          Reading(
            ecr: ecr,
            mar: cells.length > 2 ? double.tryParse(cells[2].trim()) : null,
            pitch: cells.length > 3 ? double.tryParse(cells[3].trim()) : null,
            dt: 0.1,
          ),
        );
      }
      if (rows.isEmpty) {
        error = 'replay kosong ($replayAsset)';
        return;
      }
      var i = 0;
      _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        onReading(rows[i % rows.length]);
        i++;
      });
    } catch (e) {
      error = 'replay: $e';
    }
  }

  // ── SIM ─────────────────────────────────────────────────
  void _startSim() {
    final t0 = DateTime.now();
    _timer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      final t = DateTime.now().difference(t0).inMilliseconds / 1000.0;
      final phase = t % 34;
      final double ecr;
      double mar = 0.10;
      double pitch = 0;
      if (phase > 30 && phase < 33.6) {
        ecr = 0.16; // penutupan panjang -> alarm
      } else if (phase % 4 < 0.18) {
        ecr = 0.22; // kedipan
      } else {
        ecr = 0.40 + 0.010 * math.sin(t * 2.1);
      }
      if (phase > 12 && phase < 15.5) mar = 0.32; // menguap
      if (phase > 22 && phase < 23.4) pitch = 22; // menunduk
      onReading(Reading(ecr: ecr, mar: mar, pitch: pitch, dt: 1 / 30));
    });
  }
}
