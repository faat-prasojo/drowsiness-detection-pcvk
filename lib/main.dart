import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

// ─────────────────────────────  palet  ─────────────────────────────
const _bg = Color(0xFF0A0B0C);
const _line = Color(0xFF23272B);
const _ink = Color(0xFFECE9E4);
const _dim = Color(0xFF7D858D);
const _amber = Color(0xFFD9A441);
const _red = Color(0xFFE2503F);

enum Mode { live, replay, sim }
enum _UiState { calib, safe, warn, alert, away }

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: _bg,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const EcrApp());
}

class EcrApp extends StatelessWidget {
  const EcrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ECR Monitor',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _bg,
        colorScheme: const ColorScheme.dark(
          primary: _amber,
          surface: _bg,
          onSurface: _ink,
        ),
      ),
      home: const MonitorPage(),
    );
  }
}

// ─────────────────────────────  mesin  ─────────────────────────────
class Sample {
  const Sample(this.t, this.v);
  final double t;
  final double v;
}

class Engine {
  static const calSec = 5.0;
  static const closeSec = 2.0;
  static const blinkMin = 0.10;
  static const blinkMax = 0.40;

  final Stopwatch clock = Stopwatch();
  final List<double> _cal = [];
  final List<Sample> hist = [];
  final List<double> _blinkAt = [];

  double? thr;
  double closed = 0;
  double longest = 0;
  double? ratio;
  bool face = false;

  bool get calibrating => thr == null;

  void reset() {
    _cal.clear();
    hist.clear();
    _blinkAt.clear();
    thr = null;
    closed = 0;
    longest = 0;
    ratio = null;
    clock
      ..reset()
      ..start();
  }

  double get t => clock.elapsedMilliseconds / 1000.0;

  double get perclos {
    if (hist.isEmpty || thr == null) return 0;
    final n = hist.where((s) => s.v < thr!).length;
    return n / hist.length;
  }

  int get blinkPerMin => _blinkAt.length;

  bool get alert => closed >= closeSec;

  void tick(double? r, double dt) {
    face = r != null;
    if (r != null && r.isFinite) {
      ratio = r;
      if (calibrating) {
        _cal.add(r);
        if (t >= calSec && _cal.length >= 10) _finishCal();
        return;
      }
      final shut = r < thr!;
      if (shut) {
        closed += dt;
        if (closed > longest) longest = closed;
      } else {
        if (closed >= blinkMin && closed <= blinkMax) _blinkAt.add(t);
        closed = 0;
      }
      hist.add(Sample(t, r));
      while (hist.isNotEmpty && t - hist.first.t > 60) {
        hist.removeAt(0);
      }
      while (_blinkAt.isNotEmpty && t - _blinkAt.first > 60) {
        _blinkAt.removeAt(0);
      }
    } else {
      closed = 0;
    }
  }

  void _finishCal() {
    final s = [..._cal]..sort();
    final med = _median(s);
    final dev = s.map((v) => (v - med).abs()).toList()..sort();
    final mad = 1.4826 * _median(dev);
    thr = med - math.max(2 * mad, 0.03);
  }

  double _median(List<double> s) => s.isEmpty
      ? 0
      : (s.length.isOdd
          ? s[s.length ~/ 2]
          : (s[s.length ~/ 2 - 1] + s[s.length ~/ 2]) / 2);
}

// ─────────────────────────────  layar  ─────────────────────────────
class MonitorPage extends StatefulWidget {
  const MonitorPage({super.key});
  @override
  State<MonitorPage> createState() => _MonitorPageState();
}

class _MonitorPageState extends State<MonitorPage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final Engine _e = Engine();

  CameraController? _cam;
  FaceDetector? _det;
  InputImageRotation? _rot;
  bool _busy = false;
  String? _err;

  static const _kDemo = bool.fromEnvironment('DEMO');
  static bool get _liveSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Mode _mode = _kDemo ? Mode.sim : (_liveSupported ? Mode.live : Mode.replay);
  Timer? _feed;
  Timer? _ui;
  int alarmCount = 0;
  DateTime _lastBeep = DateTime.fromMillisecondsSinceEpoch(0);
  bool _alertSeen = false;

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _e.reset();
    _mulai(_mode);

    _ui = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted) return;
      setState(() {});

      if (_e.alert != _alertSeen) {
        _alertSeen = _e.alert;
        if (_alertSeen) {
          alarmCount++;
          if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
        } else {
          _pulse
            ..stop()
            ..value = 0;
        }
      }
      if (_alertSeen &&
          DateTime.now().difference(_lastBeep) > const Duration(seconds: 2)) {
        _lastBeep = DateTime.now();
        SystemSound.play(SystemSoundType.alert);
        HapticFeedback.heavyImpact();
      }
    });
  }

  // ── pilih mode ───────────────────────────────────────────
  void _mulai(Mode m) {
    _feed?.cancel();
    switch (m) {
      case Mode.live:
        _startCamera();
      case Mode.replay:
        _startReplay();
      case Mode.sim:
        _startSim();
    }
  }

  void _nextMode() {
    final urutan = <Mode>[if (_liveSupported) Mode.live, Mode.replay, Mode.sim];
    final i = urutan.indexOf(_mode);
    final next = urutan[(i + 1) % urutan.length];
    setState(() => _mode = next);
    _e.reset();
    _mulai(next);
  }

  // ── kamera + ML Kit ──────────────────────────────────────
  Future<void> _startCamera() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) throw 'tidak ada kamera';
      final cam = cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cams.first,
      );
      final c = CameraController(cam, ResolutionPreset.medium,
          enableAudio: false, imageFormatGroup: ImageFormatGroup.yuv420);
      await c.initialize();
      _rot = InputImageRotationValue.fromRawValue(cam.sensorOrientation);
      _det = FaceDetector(
        options: FaceDetectorOptions(
          enableContours: true,
          enableClassification: true,
          performanceMode: FaceDetectorMode.fast,
        ),
      );
      await c.startImageStream(_onFrame);
      if (!mounted) return;
      setState(() => _cam = c);
    } catch (e) {
      if (!mounted) return;
      setState(() => _err = '$e');
    }
  }

  Future<void> _onFrame(CameraImage img) async {
    if (_busy || _mode != Mode.live || _det == null || _rot == null) return;
    _busy = true;
    try {
      final input = InputImage.fromBytes(
        bytes: _nv21(img),
        metadata: InputImageMetadata(
          size: Size(img.width.toDouble(), img.height.toDouble()),
          rotation: _rot!,
          format: InputImageFormat.nv21,
          bytesPerRow: img.planes.first.bytesPerRow,
        ),
      );
      final faces = await _det!.processImage(input);
      if (faces.isEmpty) {
        _e.tick(null, 0);
      } else {
        final f = faces.reduce((a, b) =>
            a.boundingBox.width * a.boundingBox.height >=
                    b.boundingBox.width * b.boundingBox.height
                ? a
                : b);
        _e.tick(_eyeRatio(f), 1 / 30);
      }
    } catch (_) {
      // frame rusak, lewati
    } finally {
      _busy = false;
    }
  }

  double? _eyeRatio(Face f) {
    final l = f.contours[FaceContourType.leftEye]?.points;
    final r = f.contours[FaceContourType.rightEye]?.points;
    if (l == null || r == null || l.length < 3 || r.length < 3) {
      final p = f.leftEyeOpenProbability;
      final q = f.rightEyeOpenProbability;
      if (p == null && q == null) return null;
      return ((p ?? q!) + (q ?? p!)) / 2;
    }
    return (_spread(l) + _spread(r)) / 2;
  }

  double _spread(List<dynamic> points) {
    var minX = 1e9, maxX = -1e9, minY = 1e9, maxY = -1e9;
    for (final p in points) {
      minX = math.min(minX, p.x.toDouble());
      maxX = math.max(maxX, p.x.toDouble());
      minY = math.min(minY, p.y.toDouble());
      maxY = math.max(maxY, p.y.toDouble());
    }
    final w = math.max(maxX - minX, 1.0);
    return (maxY - minY) / w;
  }

  Uint8List _nv21(CameraImage image) {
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

  // ── replay data asli ─────────────────────────────────────
  Future<void> _startReplay() async {
    _feed?.cancel();
    _e.reset();
    final raw = await rootBundle.loadString('assets/replay.csv');
    final rows = <double>[];
    for (final line in raw.split('\n').skip(1)) {
      final p = line.trim().split(',');
      if (p.length < 2) continue;
      final v = double.tryParse(p[1]);
      if (v != null) rows.add(v);
    }
    if (rows.isEmpty) return;
    var i = 0;
    _feed = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted) return;
      _e.tick(rows[i % rows.length], 0.1);
      i++;
    });
  }

  // ── simulasi ─────────────────────────────────────────────
  void _startSim() {
    _feed?.cancel();
    _e.reset();
    final t0 = DateTime.now();
    _feed = Timer.periodic(const Duration(milliseconds: 33), (_) {
      if (!mounted) return;
      final t = DateTime.now().difference(t0).inMilliseconds / 1000.0;
      final phase = t % 26;
      double v;
      if (phase > 22 && phase < 25.6) {
        v = 0.16;
      } else if (phase % 4 < 0.18) {
        v = 0.22;
      } else {
        v = 0.40 + 0.010 * math.sin(t * 2.1);
      }
      _e.tick(v, 1 / 30);
    });
  }

  void _recalibrate() {
    _e.reset();
    _alertSeen = false;
    _pulse
      ..stop()
      ..value = 0;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ui?.cancel();
    _feed?.cancel();
    _pulse.dispose();
    _cam?.dispose();
    _det?.close();
    super.dispose();
  }

  // ─────────────────────────────  UI  ─────────────────────────────
  @override
  Widget build(BuildContext context) {
    final state = _state();
    final tint = switch (state) {
      _UiState.alert => _red,
      _UiState.warn || _UiState.calib => _amber,
      _ => _ink,
    };

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: _preview()),
          if (_mode == Mode.live)
            Positioned.fill(child: IgnorePointer(child: _scrim())),
          if (state == _UiState.alert)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, _) => ColoredBox(
                    color: _red.withValues(alpha: 0.10 + 0.10 * _pulse.value),
                  ),
                ),
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _topBar(),
                  const SizedBox(height: 12),
                  Container(height: 1, color: _line),
                  const Spacer(),
                  _stateBar(state),
                  const SizedBox(height: 18),
                  _headline(state, tint),
                  const SizedBox(height: 16),
                  _metric(),
                  const Spacer(),
                  _spark(),
                  const SizedBox(height: 14),
                  _stats(),
                  const SizedBox(height: 14),
                  _calibrateButton(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  _UiState _state() {
    final e = _e;
    if (e.calibrating) return _UiState.calib;
    if (e.alert) return _UiState.alert;
    if (!e.face) return _UiState.away;
    if (e.closed >= 0.8) return _UiState.warn;
    return _UiState.safe;
  }

  String _headlineText(_UiState s) => switch (s) {
        _UiState.calib => 'KALIBRASI',
        _UiState.alert => 'BERHENTI',
        _UiState.warn => 'HATI-HATI',
        _UiState.away => 'WAJAH TIDAK TERLIHAT',
        _UiState.safe => 'AMAN',
      };

  String _hint(_UiState s) {
    final e = _e;
    return switch (s) {
      _UiState.calib =>
        '${(Engine.calSec - e.t).clamp(0.0, Engine.calSec).toStringAsFixed(1)} dtk · lihat kamera, mata terbuka',
      _UiState.alert =>
        'Tepi jalan dan istirahat. Alarm berbunyi sampai mata terbuka.',
      _UiState.warn => 'Mata mulai menutup (${e.closed.toStringAsFixed(1)} dtk).',
      _UiState.away => 'Posisikan wajah di depan kamera.',
      _UiState.safe => 'Mata terbuka normal.',
    };
  }

  Widget _topBar() {
    return Row(
      children: [
        Text('ECR', style: _label(_ink, 13, w: FontWeight.w700, ls: 4)),
        const SizedBox(width: 7),
        Container(width: 1, height: 9, color: _line),
        const SizedBox(width: 7),
        Text('MONITOR', style: _label(_dim, 9, ls: 2.4)),
        const Spacer(),
        InkWell(
          onTap: _help,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text('?', style: _label(_dim, 12)),
          ),
        ),
        const SizedBox(width: 2),
        InkWell(
          onTap: _nextMode,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: BoxDecoration(
              border: Border.all(color: _mode == Mode.live ? _line : _amber),
            ),
            child: Text(
                switch (_mode) {
                  Mode.live => 'LIVE',
                  Mode.replay => 'REPLAY',
                  Mode.sim => 'SIM',
                },
                style: _label(_mode == Mode.live ? _dim : _amber, 8.5, ls: 1.6)),
          ),
        ),
      ],
    );
  }

  Widget _stateBar(_UiState s) {
    final aktif = switch (s) {
      _UiState.warn => 1,
      _UiState.alert => 2,
      _ => 0,
    };
    final warna = [_ink, _amber, _red];
    return Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              height: 4,
              color: i <= aktif
                  ? warna[aktif].withValues(alpha: i == aktif ? 1 : 0.45)
                  : _line,
            ),
          ),
        ],
        const SizedBox(width: 10),
        Text(['AMAN', 'HATI-HATI', 'BERHENTI'][aktif],
            style: _label(warna[aktif], 8, ls: 1.4)),
      ],
    );
  }

  Widget _headline(_UiState s, Color tint) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 220),
          style: _label(tint, 26, w: FontWeight.w700, ls: 2.4),
          child: Text(_headlineText(s), maxLines: 2, softWrap: true),
        ),
        const SizedBox(height: 4),
        Text(_hint(s),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _label(_dim, 10, ls: 0.3)),
      ],
    );
  }

  Widget _metric() {
    final e = _e;
    final v = e.ratio;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(v == null ? '—' : v.toStringAsFixed(3),
            style: _num(_ink, 56).copyWith(height: 0.95, letterSpacing: -2)),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('RASIO MATA', style: _label(_dim, 8.5, ls: 2)),
              const SizedBox(height: 3),
              Text('ambang ${e.thr?.toStringAsFixed(3) ?? '—'}',
                  style: _num(_dim, 11)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _spark() {
    final e = _e;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SizedBox(
          height: 60,
          width: double.infinity,
          child: CustomPaint(
            painter: _SparkPainter(
              samples: e.hist,
              thr: e.thr,
              now: e.t,
              closed: e.ratio != null && e.thr != null && e.ratio! < e.thr!,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text('60 DETIK TERAKHIR', style: _label(_dim, 7.5, ls: 1.4)),
      ],
    );
  }

  Widget _stats() {
    final e = _e;
    return Row(
      children: [
        _stat('SESI', _mmss(e.t)),
        _stat('PERCLOS',
            e.calibrating ? '—' : '${(e.perclos * 100).toStringAsFixed(0)}%'),
        _stat('KEDIP/MNT', e.calibrating ? '—' : '${e.blinkPerMin}'),
        _stat('ALARM', '$alarmCount'),
      ],
    );
  }

  Widget _stat(String k, String v) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(v, style: _num(_ink, 15)),
          const SizedBox(height: 3),
          Text(k, style: _label(_dim, 7.5, ls: 1.4)),
        ],
      ),
    );
  }

  String _mmss(double t) {
    final m = (t ~/ 60).toString().padLeft(2, '0');
    final s = (t % 60).floor().toString().padLeft(2, '0');
    return '$m:$s';
  }

  Widget _calibrateButton() {
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: _line),
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          foregroundColor: _ink,
        ),
        onPressed: _recalibrate,
        child: Text('KALIBRASI ULANG', style: _label(_ink, 10, ls: 2.6)),
      ),
    );
  }

  void _help() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('CARA PAKAI',
                style: _label(_ink, 12, ls: 3, w: FontWeight.w700)),
            const SizedBox(height: 18),
            _langkah('1', 'Pasang HP menghadap wajah, jarak 40–60 cm.'),
            _langkah('2', 'Saat KALIBRASI, buka mata dan lihat kamera 5 detik.'),
            _langkah('3',
                'Saat berkendara: hijau/putih = aman, kuning = hati-hati, merah = berhenti.'),
            const SizedBox(height: 18),
            Text(
              'Aplikasi hanya memberi peringatan. Keselamatan tetap di tangan pengemudi.',
              style: _label(_dim, 9.5, ls: 0.2),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: _line),
                  shape:
                      const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                ),
                onPressed: () => Navigator.pop(context),
                child: Text('MENGERTI', style: _label(_ink, 10, ls: 2.4)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _langkah(String n, String t) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(n, style: _num(_amber, 12)),
          const SizedBox(width: 12),
          Expanded(child: Text(t, style: _label(_ink, 11, ls: 0.2))),
        ],
      ),
    );
  }

  Widget _preview() {
    if (_mode != Mode.live) {
      return CustomPaint(
        painter: _EmptyPainter(
            label: _mode == Mode.replay ? 'REPLAY  ·  DATA ASLI' : 'SIMULASI'),
        child: const SizedBox.expand(),
      );
    }
    final c = _cam;
    if (c == null || !c.value.isInitialized) {
      return Center(
        child: _err == null
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 1.4, color: _dim),
              )
            : Padding(
                padding: const EdgeInsets.all(32),
                child: Text('kamera tidak siap\n$_err',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _dim, fontSize: 12)),
              ),
      );
    }
    return Center(child: CameraPreview(c));
  }

  Widget _scrim() {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _bg.withValues(alpha: 0.94),
            _bg.withValues(alpha: 0.55),
            _bg.withValues(alpha: 0.30),
            _bg.withValues(alpha: 0.55),
            _bg.withValues(alpha: 0.97),
          ],
          stops: const [0, 0.28, 0.52, 0.72, 1],
        ),
      ),
    );
  }

  TextStyle _label(Color c, double size,
          {double ls = 1, FontWeight w = FontWeight.w500}) =>
      TextStyle(
        color: c,
        fontSize: size,
        letterSpacing: ls,
        fontWeight: w,
        fontFeatures: const [ui.FontFeature.tabularFigures()],
      );

  TextStyle _num(Color c, double size) => TextStyle(
        color: c,
        fontSize: size,
        fontFamily: 'monospace',
        fontWeight: FontWeight.w500,
        fontFeatures: const [ui.FontFeature.tabularFigures()],
      );
}

// ─────────────────────────────  painter  ─────────────────────────────
class _SparkPainter extends CustomPainter {
  _SparkPainter({
    required this.samples,
    required this.thr,
    required this.now,
    required this.closed,
  });

  final List<Sample> samples;
  final double? thr;
  final double now;
  final bool closed;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = _line
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    if (thr != null) {
      final y = _y(thr!, size);
      final dash = Paint()
        ..color = _amber.withValues(alpha: 0.55)
        ..strokeWidth = 1;
      for (var x = 0.0; x < size.width; x += 6) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 3, size.width), y), dash);
      }
      final tp = TextPainter(
        text: TextSpan(
          text: 'AMBANG',
          style: TextStyle(
            color: _amber.withValues(alpha: 0.6),
            fontSize: 7,
            letterSpacing: 2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height - 2));
    }

    if (samples.length < 2) return;
    final path = Path();
    final fill = Path();
    for (var i = 0; i < samples.length; i++) {
      final s = samples[i];
      final x = size.width - (now - s.t) / 60 * size.width;
      final y = _y(s.v, size);
      if (i == 0) {
        path.moveTo(x, y);
        fill.moveTo(x, size.height);
        fill.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fill.lineTo(x, y);
      }
    }
    fill
      ..lineTo(size.width - (now - samples.last.t) / 60 * size.width, size.height)
      ..close();

    final base = closed ? _red : _ink;
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [base.withValues(alpha: 0.13), base.withValues(alpha: 0.0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = base
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
  }

  double _y(double v, Size s) {
    const lo = 0.1, hi = 0.6;
    final t = ((v - lo) / (hi - lo)).clamp(0.0, 1.0);
    return s.height - t * s.height;
  }

  @override
  bool shouldRepaint(_SparkPainter old) => true;
}

class _EmptyPainter extends CustomPainter {
  _EmptyPainter({this.label = 'SIMULASI'});
  final String label;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _bg);

    final grid = Paint()
      ..color = _ink.withValues(alpha: 0.045)
      ..strokeWidth = 1;
    for (var i = 1; i < 8; i++) {
      final y = size.height * i / 8;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    const m = 18.0, len = 18.0;
    final frame = Paint()
      ..color = _dim.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    canvas.drawLine(const Offset(m, m), const Offset(m + len, m), frame);
    canvas.drawLine(const Offset(m, m), const Offset(m, m + len), frame);
    canvas.drawLine(Offset(size.width - m, m), Offset(size.width - m - len, m), frame);
    canvas.drawLine(Offset(size.width - m, m), Offset(size.width - m, m + len), frame);

    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
            color: Color(0xFF9AA2AA), fontSize: 8, letterSpacing: 3.2),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(size.width / 2 - tp.width / 2, m + 40));
  }

  @override
  bool shouldRepaint(_EmptyPainter old) => false;
}
