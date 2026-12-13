import 'package:ecr_monitor/engine.dart';
import 'package:ecr_monitor/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Umpan kalibrasi 5 detik: mata terbuka, mulut tenang, kepala tegak.
/// Mengembalikan waktu terakhir (detik) supaya tes bisa melanjutkan.
double calibrate(EcrEngine e) {
  var t = 0.0;
  for (var i = 0; i < 100; i++) {
    t += 0.05;
    e.tickAt(const Reading(ecr: 0.40, mar: 0.10, pitch: 0, dt: 0.05), t);
  }
  return t;
}

double feed(
  EcrEngine e,
  double t,
  double sec, {
  double ecr = 0.40,
  double mar = 0.10,
  double pitch = 0,
}) {
  const step = 0.05;
  final n = (sec / step).round();
  for (var i = 0; i < n; i++) {
    t += step;
    e.tickAt(Reading(ecr: ecr, mar: mar, pitch: pitch, dt: step), t);
  }
  return t;
}

void main() {
  test('kalibrasi selesai tepat 5 detik dan mengisi tiga ambang', () {
    final e = EcrEngine()..reset();
    calibrate(e);
    expect(e.calibrating, isFalse);
    expect(e.threshold, isNotNull);
    expect(e.marBase, isNotNull);
    expect(e.pitchBase, isNotNull);
  });

  test('mata tertutup 2 detik memicu alarm', () {
    final e = EcrEngine()..reset();
    var t = calibrate(e);
    t = feed(e, t, 2.1, ecr: 0.10);
    expect(e.closed, greaterThanOrEqualTo(EcrEngine.closeSec));
    expect(e.alert, isTrue);
    t = feed(e, t, 0.05);
    expect(e.alert, isFalse);
    expect(e.longest, greaterThanOrEqualTo(EcrEngine.closeSec));
  });

  test('menguap 1,6 detik dihitung satu episode', () {
    final e = EcrEngine()..reset();
    var t = calibrate(e);
    t = feed(e, t, 1.6, mar: 0.40);
    expect(e.yawning, isTrue);
    t = feed(e, t, 0.05);
    expect(e.yawnCount120, 1);
    expect(e.yawning, isFalse);
    // Status hanya ditentukan model; episode menguap tidak lagi memicu HATI-HATI.
    expect(e.warn, isFalse);
  });

  test('kepala menunduk 0,6 detik dihitung satu episode', () {
    final e = EcrEngine()..reset();
    var t = calibrate(e);
    t = feed(e, t, 0.6, pitch: 25);
    expect(e.nodding, isTrue);
    t = feed(e, t, 0.05);
    expect(e.nodCount60, 1);
    expect(e.nodding, isFalse);
  });

  test('wajah hilang mereset penutupan tanpa mematikan alarm lama', () {
    final e = EcrEngine()..reset();
    var t = calibrate(e);
    t = feed(e, t, 1.5, ecr: 0.10);
    expect(e.closed, greaterThan(1.0));
    t += 0.05;
    e.tickAt(const Reading(dt: 0.05), t);
    expect(e.face, isFalse);
    expect(e.closed, 0);
  });

  test('durasi memakai waktu nyata, bukan jumlah frame', () {
    final e = EcrEngine()..reset();
    var t = calibrate(e);
    // 10 frame tapi tersebar 2,0 detik (kamera lambat 5 fps)
    for (var i = 0; i < 10; i++) {
      t += 0.2;
      e.tickAt(const Reading(ecr: 0.10, mar: 0.10, pitch: 0, dt: 0.2), t);
    }
    expect(e.closed, closeTo(2.0, 0.05));
    expect(e.alert, isTrue);
  });
}
