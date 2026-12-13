import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

/// Suara alarm: satu berkas WAV pendek yang diulang selama status BERHENTI.
///
/// Dibuat lazy supaya layar uji (tanpa plugin audio) tidak menyentuh channel
/// platform sampai alarm benar-benar berbunyi.
class AlarmPlayer {
  AudioPlayer? _player;
  bool _on = false;

  bool get playing => _on;

  Future<void> start() async {
    if (_on) return;
    _on = true;
    try {
      final p = _player ??= AudioPlayer();
      await p.setReleaseMode(ReleaseMode.loop);
      await p.setVolume(1.0);
      await p.play(AssetSource('audio/alarm.wav'));
    } catch (_) {
      // audio tidak tersedia (mis. platform tanpa plugin): diam saja
    }
  }

  Future<void> stop() async {
    if (!_on) return;
    _on = false;
    try {
      await _player?.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    _on = false;
    try {
      await _player?.dispose();
    } catch (_) {}
    _player = null;
  }
}
