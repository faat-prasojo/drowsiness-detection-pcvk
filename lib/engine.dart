import 'dart:math' as math;

import 'models.dart';

/// Mesin aturan: rasio mata -> ambang per orang -> durasi penutupan -> alarm.
///
/// Ambang dihitung sekali dari [calSec] detik pertama:
/// median − max(2·MAD, 0,03). Setelah itu rasio di bawah ambang dihitung
/// sebagai mata tertutup; ≥ [closeSec] detik memicu alarm.
class EcrEngine {
  static const calSec = 5.0;
  static const closeSec = 2.0;
  static const blinkMin = 0.10;
  static const blinkMax = 0.40;

  final Stopwatch _clock = Stopwatch();
  final List<double> _cal = [];
  final List<Sample> _hist = [];
  final List<double> _blinkAt = [];

  double? threshold;
  double closed = 0;
  double longest = 0;
  double? ratio;
  bool face = false;

  bool get calibrating => threshold == null;
  bool get alert => closed >= closeSec;
  double get elapsed => _clock.elapsedMilliseconds / 1000.0;
  List<Sample> get history => List.unmodifiable(_hist);

  /// Porsi frame mata tertutup selama 60 detik terakhir.
  double get perclos {
    if (_hist.isEmpty || threshold == null) return 0;
    final shut = _hist.where((s) => s.v < threshold!).length;
    return shut / _hist.length;
  }

  /// Jumlah kedipan dalam 60 detik terakhir.
  int get blinkPerMin => _blinkAt.length;

  void reset() {
    _cal.clear();
    _hist.clear();
    _blinkAt.clear();
    threshold = null;
    closed = 0;
    longest = 0;
    ratio = null;
    face = false;
    _clock
      ..reset()
      ..start();
  }

  /// [r] null berarti wajah tidak terdeteksi. [dt] dalam detik.
  void tick(double? r, double dt) {
    face = r != null;
    if (r == null || !r.isFinite) {
      closed = 0;
      return;
    }
    ratio = r;
    if (calibrating) {
      _cal.add(r);
      if (elapsed >= calSec && _cal.length >= 10) _finishCalibration();
      return;
    }

    if (r < threshold!) {
      closed += dt;
      if (closed > longest) longest = closed;
    } else {
      if (closed >= blinkMin && closed <= blinkMax) _blinkAt.add(elapsed);
      closed = 0;
    }

    _hist.add(Sample(elapsed, r));
    while (_hist.isNotEmpty && elapsed - _hist.first.t > 60) {
      _hist.removeAt(0);
    }
    while (_blinkAt.isNotEmpty && elapsed - _blinkAt.first > 60) {
      _blinkAt.removeAt(0);
    }
  }

  void _finishCalibration() {
    final sorted = [..._cal]..sort();
    final med = _median(sorted);
    final dev = sorted.map((v) => (v - med).abs()).toList()..sort();
    final mad = 1.4826 * _median(dev);
    threshold = med - math.max(2 * mad, 0.03);
  }

  double _median(List<double> s) {
    if (s.isEmpty) return 0;
    final mid = s.length ~/ 2;
    return s.length.isOdd ? s[mid] : (s[mid - 1] + s[mid]) / 2;
  }
}
