import 'dart:math' as math;

import 'model/rf.dart';
import 'models.dart';

/// Mesin aturan + model: mata (ECR), mulut (MAR), kepala (pitch).
///
/// Ambang dihitung dari [calSec] detik pertama, mengikuti eksperimen Python:
/// - mata  : median − max(2·MAD, 0,03)
/// - mulut : median + max(0,08; 2,5·MAD) → menguap bila bertahan [yawnSec]
/// - kepala: median + max(6°; 3·MAD)     → menunduk bila bertahan [nodSec]
///
/// Kalau [model] tersedia, status utama diambil dari probabilitas kantuk
/// model (fitur per jendela 10 detik). Aturan durasi tetap jadi pengaman:
/// mata tertutup ≥ [closeSec] selalu BERHENTI, apa pun kata model.
class EcrEngine {
  EcrEngine({this.model});

  Rf? model;
  static const calSec = 5.0;
  static const closeSec = 2.0;
  static const blinkMin = 0.10;
  static const blinkMax = 0.40;
  static const yawnSec = 1.5;
  static const nodSec = 0.50;

  final Stopwatch _clock = Stopwatch();
  final List<double> _calEcr = [];
  final List<double> _calMar = [];
  final List<double> _calPitch = [];
  final List<Sample> _hist = [];
  final List<double> _blinkAt = [];
  final List<double> _yawnAt = [];
  final List<double> _nodAt = [];

  double? threshold;
  double? marBase;
  double? marMargin;
  double? pitchBase;
  double? pitchMargin;

  double closed = 0;
  double longest = 0;
  double yawnOpen = 0;
  double nodDown = 0;
  double? ratio;
  double? mar;
  double? pitch;
  bool face = false;
  bool yawning = false;
  bool nodding = false;
  bool _yawnOn = false;
  bool _nodOn = false;

  /// true bila sinyal mata berupa probabilitas (0..1), bukan rasio kontur.
  bool eyeProb = false;

  /// Diagnostik: berapa frame masuk dan berapa yang ada wajahnya.
  int frames = 0;
  int faces = 0;

  /// Waktu sampel terakhir yang diproses (detik sejak sesi mulai).
  double _now = 0;

  /// Statistik kalibrasi untuk z-score (dipakai fitur model).
  double? ecrMu, ecrSd, marMu, marSd, pitchMu, pitchSd;

  /// Probabilitas kantuk dari model, sudah dihaluskan (EMA).
  double? prob;

  final List<_Rec> _win = [];

  bool get calibrating => threshold == null;

  /// Status ditentukan model. Satu-satunya pengecualian: mata tertutup
  /// ≥ [closeSec] tetap BERHENTI sebagai pengaman darurat.
  bool get alert => closed >= closeSec || (prob ?? 0) >= 0.70;
  bool get warn => (prob ?? 0) >= 0.50;
  bool get modelActive => prob != null;
  bool get shut => ratio != null && threshold != null && ratio! < threshold!;

  /// Detik sesi berjalan (jam dinding), dipakai juga oleh penghitung SESI.
  double get elapsed => _clock.elapsedMilliseconds / 1000.0;
  List<Sample> get history => List.unmodifiable(_hist);
  int get yawnCount120 => _countWithin(_yawnAt, 120);
  int get nodCount60 => _countWithin(_nodAt, 60);

  /// Porsi frame mata tertutup selama 60 detik terakhir.
  double get perclos {
    if (_hist.isEmpty || threshold == null) return 0;
    final shut = _hist.where((s) => s.v < threshold!).length;
    return shut / _hist.length;
  }

  /// Jumlah kedipan dalam 60 detik terakhir.
  int get blinkPerMin => _countWithin(_blinkAt, 60);

  /// Kalimat pendek untuk layar: apa yang sedang terjadi.
  String get reason {
    if (calibrating) return '';
    if (closed >= closeSec) {
      return 'Mata menutup ${closed.toStringAsFixed(1)} dtk';
    }
    if (prob != null && prob! >= 0.70) {
      return 'Model menilai kantuk (${prob!.toStringAsFixed(2)})';
    }
    if (prob != null && prob! >= 0.50) {
      return 'Model menilai mulai lelah (${prob!.toStringAsFixed(2)})';
    }
    return '';
  }

  void reset() {
    _calEcr.clear();
    _calMar.clear();
    _calPitch.clear();
    _hist.clear();
    _blinkAt.clear();
    _yawnAt.clear();
    _nodAt.clear();
    threshold = null;
    marBase = null;
    marMargin = null;
    pitchBase = null;
    pitchMargin = null;
    closed = 0;
    longest = 0;
    yawnOpen = 0;
    nodDown = 0;
    ratio = null;
    mar = null;
    pitch = null;
    face = false;
    yawning = false;
    nodding = false;
    _yawnOn = false;
    _nodOn = false;
    frames = 0;
    faces = 0;
    ecrMu = null;
    ecrSd = null;
    marMu = null;
    marSd = null;
    pitchMu = null;
    pitchSd = null;
    prob = null;
    _win.clear();
    _now = 0;
    _clock
      ..reset()
      ..start();
  }

  void tick(Reading r) => _step(r, elapsed);

  /// Umpan waktu eksplisit untuk pengujian (tanpa menunggu jam dinding).
  void tickAt(Reading r, double t) => _step(r, t);

  void _step(Reading r, double t) {
    final dt = (t - _now).clamp(0.0, 1.0);
    _now = t;
    frames++;

    face = r.hasFace && r.ecr!.isFinite;
    if (!face) {
      closed = 0;
      yawning = false;
      nodding = false;
      _yawnOn = false;
      _nodOn = false;
      return;
    }
    faces++;
    eyeProb = r.eyeProb;
    ratio = r.ecr;
    if (r.mar != null) mar = r.mar;
    if (r.pitch != null) pitch = r.pitch;

    if (calibrating) {
      _calEcr.add(r.ecr!);
      if (mar != null) _calMar.add(mar!);
      if (pitch != null) _calPitch.add(pitch!);
      // Jangan pernah menggantung: 5 detik + minimal 5 sampel sudah cukup.
      if (t >= calSec - 1e-6 && _calEcr.length >= 5) _finishCalibration();
      return;
    }

    // mata
    if (r.ecr! < threshold!) {
      closed += dt;
      if (closed > longest) longest = closed;
    } else {
      if (closed >= blinkMin && closed <= blinkMax) _blinkAt.add(t);
      closed = 0;
    }

    // mulut
    if (mar != null && marBase != null) {
      if (mar! > marBase! + marMargin!) {
        _yawnOn = true;
        yawnOpen += dt;
      } else {
        if (_yawnOn && yawnOpen >= yawnSec) _yawnAt.add(t);
        _yawnOn = false;
        yawnOpen = 0;
      }
      yawning = _yawnOn && yawnOpen >= 1.0;
    }

    // kepala
    if (pitch != null && pitchBase != null) {
      if ((pitch! - pitchBase!).abs() > pitchMargin!) {
        _nodOn = true;
        nodDown += dt;
      } else {
        if (_nodOn && nodDown >= nodSec) _nodAt.add(t);
        _nodOn = false;
        nodDown = 0;
      }
      nodding = _nodOn && nodDown >= 0.3;
    }

    _win.add(_Rec(t, r.ecr!, mar, pitch));
    while (_win.isNotEmpty && t - _win.first.t > 10) {
      _win.removeAt(0);
    }
    if (model != null) _updateModel();

    _hist.add(Sample(t, r.ecr!));
    while (_hist.isNotEmpty && t - _hist.first.t > 60) {
      _hist.removeAt(0);
    }
    _prune(_blinkAt, 60);
    _prune(_yawnAt, 180);
    _prune(_nodAt, 180);
  }

  void _prune(List<double> xs, double sec) {
    while (xs.isNotEmpty && _now - xs.first > sec) {
      xs.removeAt(0);
    }
  }

  int _countWithin(List<double> xs, double sec) =>
      xs.where((t) => _now - t <= sec).length;

  void _finishCalibration() {
    final ecr = [..._calEcr]..sort();
    final med = _median(ecr);
    final dev = ecr.map((v) => (v - med).abs()).toList()..sort();
    final mad = 1.4826 * _median(dev);
    // Probabilitas ML Kit butuh margin lebih lebar: nilainya bisa berayun
    // 0,1–0,2 walau mata tetap terbuka.
    threshold = med - math.max(2 * mad, eyeProb ? 0.10 : 0.03);

    ecrMu = _mean(_calEcr);
    ecrSd = _sd(_calEcr, ecrMu!);

    if (_calMar.isNotEmpty) {
      final m = [..._calMar]..sort();
      final base = _median(m);
      final d = m.map((v) => (v - base).abs()).toList()..sort();
      final s = 1.4826 * _median(d);
      marBase = base;
      marMargin = math.max(0.08, 2.5 * s);
      marMu = _mean(_calMar);
      marSd = _sd(_calMar, marMu!);
    }

    if (_calPitch.isNotEmpty) {
      final p = [..._calPitch]..sort();
      final base = _median(p);
      final d = p.map((v) => (v - base).abs()).toList()..sort();
      final s = 1.4826 * _median(d);
      pitchBase = base;
      pitchMargin = math.max(6.0, 3 * s);
      pitchMu = _mean(_calPitch);
      pitchSd = _sd(_calPitch, pitchMu!);
    }
  }

  void _updateModel() {
    if (_win.length < 20) return;
    final dur = _win.last.t - _win.first.t;
    if (dur < 4) return;
    final p = model!.pDrowsy(_features(dur));
    prob = prob == null ? p : prob! + 0.35 * (p - prob!);
  }

  /// 20 fitur, urutannya harus sama dengan `features` di JSON model.
  List<double> _features(double dur) {
    final n = _win.length;
    final dt = dur / math.max(n - 1, 1);
    final minutes = dur / 60.0;

    final ecr = [for (final e in _win) e.ecr];
    final meanE = _mean(ecr);
    final zE = [
      for (final v in ecr) (v - ecrMu!) / (ecrSd! > 1e-6 ? ecrSd! : 1),
    ];
    final closed = [for (final v in ecr) v < threshold!];
    final perclos = closed.where((c) => c).length / n;

    final eyeRuns = _runs(closed, dt);
    final blinks = eyeRuns.where((d) => d >= blinkMin && d <= blinkMax).length;
    final alerts = eyeRuns.where((d) => d >= closeSec).length;
    final maxClose = eyeRuns.isEmpty ? 0.0 : eyeRuns.reduce(math.max);

    final marVals = [
      for (final e in _win)
        if (e.mar != null) e.mar!,
    ];
    var marZmean = 0.0, marZmax = 0.0, yawnRatio = 0.0, maxYawn = 0.0;
    var yawnCount = 0;
    final yawnMask = List<bool>.filled(n, false);
    if (marVals.isNotEmpty && marBase != null && marMu != null) {
      final zs = [
        for (final v in marVals) (v - marMu!) / (marSd! > 1e-6 ? marSd! : 1),
      ];
      marZmean = _mean(zs);
      marZmax = zs.reduce(math.max);
      for (var i = 0; i < n; i++) {
        final m = _win[i].mar;
        yawnMask[i] = m != null && m > marBase! + marMargin!;
      }
      yawnRatio = yawnMask.where((x) => x).length / n;
      final runs = _runs(yawnMask, dt);
      yawnCount = runs.where((d) => d >= yawnSec).length;
      maxYawn = runs.isEmpty ? 0.0 : runs.reduce(math.max);
    }

    final pitchVals = [
      for (final e in _win)
        if (e.pitch != null) e.pitch!,
    ];
    var pitchZmean = 0.0, pitchZmax = 0.0, nodRatio = 0.0, maxNod = 0.0;
    var nodCount = 0;
    final nodMask = List<bool>.filled(n, false);
    if (pitchVals.isNotEmpty && pitchBase != null && pitchMu != null) {
      final zs = [
        for (final v in pitchVals)
          (v - pitchMu!) / (pitchSd! > 1e-6 ? pitchSd! : 1),
      ];
      pitchZmean = _mean(zs);
      pitchZmax = zs.reduce(math.max);
      for (var i = 0; i < n; i++) {
        final p = _win[i].pitch;
        nodMask[i] = p != null && (p - pitchBase!).abs() > pitchMargin!;
      }
      nodRatio = nodMask.where((x) => x).length / n;
      final runs = _runs(nodMask, dt);
      nodCount = runs.where((d) => d >= nodSec).length;
      maxNod = runs.isEmpty ? 0.0 : runs.reduce(math.max);
    }

    var eyeOrYawn = 0;
    var anyDrowsy = 0;
    for (var i = 0; i < n; i++) {
      if (closed[i] || yawnMask[i]) eyeOrYawn++;
      if (closed[i] || yawnMask[i] || nodMask[i]) anyDrowsy++;
    }

    return [
      meanE / threshold!,
      _mean(zE),
      zE.reduce(math.min),
      perclos,
      blinks.toDouble(),
      minutes > 0 ? blinks / minutes : 0.0,
      maxClose,
      alerts.toDouble(),
      marZmean,
      marZmax,
      yawnRatio,
      yawnCount.toDouble(),
      maxYawn,
      pitchZmean,
      pitchZmax,
      nodRatio,
      nodCount.toDouble(),
      maxNod,
      eyeOrYawn / n,
      anyDrowsy / n,
    ];
  }

  /// Panjang tiap segmen `true` berturut-turut, dalam detik.
  List<double> _runs(List<bool> mask, double dt) {
    final out = <double>[];
    var on = false;
    var start = 0;
    for (var i = 0; i < mask.length; i++) {
      if (mask[i] && !on) {
        on = true;
        start = i;
      } else if (!mask[i] && on) {
        on = false;
        out.add((i - start) * dt);
      }
    }
    if (on) out.add((mask.length - start) * dt);
    return out;
  }

  double _mean(List<double> xs) =>
      xs.isEmpty ? 0 : xs.reduce((a, b) => a + b) / xs.length;

  double _sd(List<double> xs, double mu) {
    if (xs.length < 2) return 0;
    final v =
        xs.map((x) => (x - mu) * (x - mu)).reduce((a, b) => a + b) /
        (xs.length - 1);
    return math.sqrt(v);
  }

  double _median(List<double> s) {
    if (s.isEmpty) return 0;
    final mid = s.length ~/ 2;
    return s.length.isOdd ? s[mid] : (s[mid - 1] + s[mid]) / 2;
  }
}

class _Rec {
  const _Rec(this.t, this.ecr, this.mar, this.pitch);
  final double t;
  final double ecr;
  final double? mar;
  final double? pitch;
}
