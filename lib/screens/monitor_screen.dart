import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine.dart';
import '../models.dart';
import '../services/signal_hub.dart';
import '../theme.dart';
import '../widgets/detail_sheet.dart';
import '../widgets/empty_backdrop.dart';
import '../widgets/help_sheet.dart';
import '../widgets/spark_chart.dart';
import '../widgets/state_band.dart';

/// Layar pemantau: satu status besar, satu angka, satu grafik.
class MonitorScreen extends StatefulWidget {
  const MonitorScreen({super.key});

  @override
  State<MonitorScreen> createState() => _MonitorScreenState();
}

class _MonitorScreenState extends State<MonitorScreen>
    with SingleTickerProviderStateMixin {
  final EcrEngine _engine = EcrEngine();
  late final SignalHub _hub = SignalHub(onRatio: _engine.tick);

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  static const _demo = bool.fromEnvironment('DEMO');
  late Mode _mode =
      _demo ? Mode.sim : (SignalHub.liveSupported ? Mode.live : Mode.replay);

  Timer? _ui;
  bool _alertSeen = false;
  int _alarms = 0;
  DateTime _lastAlertAt = DateTime.fromMillisecondsSinceEpoch(0);

  List<Mode> get _modes =>
      [if (SignalHub.liveSupported) Mode.live, Mode.replay, Mode.sim];

  @override
  void initState() {
    super.initState();
    _engine.reset();
    _hub.start(_mode);
    _ui = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted) return;
      _checkAlert();
      setState(() {});
    });
  }

  void _checkAlert() {
    final alert = _engine.alert;
    if (alert != _alertSeen) {
      _alertSeen = alert;
      if (alert) {
        _alarms++;
        _pulse.repeat(reverse: true);
      } else {
        _pulse
          ..stop()
          ..value = 0;
      }
    }
    if (_alertSeen &&
        DateTime.now().difference(_lastAlertAt) > const Duration(seconds: 2)) {
      _lastAlertAt = DateTime.now();
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.heavyImpact();
    }
  }

  void _nextMode() {
    final next = _modes[(_modes.indexOf(_mode) + 1) % _modes.length];
    _switchMode(next);
  }

  void _switchMode(Mode mode) {
    setState(() => _mode = mode);
    _restartSession();
    _hub.start(mode);
  }

  void _recalibrate() {
    _restartSession();
  }

  void _restartSession() {
    _engine.reset();
    _alertSeen = false;
    _pulse
      ..stop()
      ..value = 0;
  }

  @override
  void dispose() {
    _ui?.cancel();
    _hub.dispose();
    _pulse.dispose();
    super.dispose();
  }

  // ── keadaan ──────────────────────────────────────────────
  UiState get _state {
    if (_engine.calibrating) return UiState.calib;
    if (_engine.alert) return UiState.alert;
    if (!_engine.face) return UiState.away;
    if (_engine.closed >= 0.8) return UiState.warn;
    return UiState.safe;
  }

  String get _title => switch (_state) {
        UiState.calib => 'KALIBRASI',
        UiState.alert => 'BERHENTI',
        UiState.warn => 'HATI-HATI',
        UiState.away => 'WAJAH TIDAK TERLIHAT',
        UiState.safe => 'AMAN',
      };

  String get _action {
    if (_state == UiState.calib) {
      if (!_engine.face) return 'Posisikan wajah di depan kamera.';
      final left =
          (EcrEngine.calSec - _engine.elapsed).clamp(0.0, EcrEngine.calSec);
      return 'Buka mata, lihat kamera. ${left.toStringAsFixed(1)} dtk lagi.';
    }
    return switch (_state) {
      UiState.alert => 'Tepi jalan dan istirahat. Alarm berhenti saat mata terbuka.',
      UiState.warn =>
        'Mata mulai menutup (${_engine.closed.toStringAsFixed(1)} dtk). Siap berhenti.',
      UiState.away => 'Posisikan wajah di depan kamera.',
      _ => 'Mata terbuka normal. Lanjut berkendara.',
    };
  }

  double get _progress => switch (_state) {
        UiState.calib =>
          (_engine.elapsed / EcrEngine.calSec).clamp(0.0, 1.0),
        _ => (_engine.closed / EcrEngine.closeSec).clamp(0.0, 1.0),
      };

  bool get _shut =>
      _engine.ratio != null &&
      _engine.threshold != null &&
      _engine.ratio! < _engine.threshold!;

  // ─────────────────────────────  UI  ─────────────────────────────
  @override
  Widget build(BuildContext context) {
    final state = _state;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: _preview()),
          if (_mode == Mode.live)
            Positioned.fill(child: IgnorePointer(child: _scrim())),
          if (state == UiState.alert)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, _) => ColoredBox(
                    color: kRed.withValues(alpha: 0.10 + 0.10 * _pulse.value),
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
                    Container(height: 1, color: kLine),
                    const SizedBox(height: 16),
                    Expanded(
                      flex: 5,
                      child: StateBand(
                        state: state,
                        title: _title,
                        action: _action,
                        progress: _progress,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _metric(),
                    Expanded(
                      flex: 4,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          _spark(),
                          const SizedBox(height: 12),
                          _stats(),
                          const SizedBox(height: 14),
                          _actions(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar() {
    return Row(
      children: [
        Text('ECR', style: labelStyle(kInk, 13, letterSpacing: 4, weight: FontWeight.w700)),
        const SizedBox(width: 7),
        Container(width: 1, height: 9, color: kLine),
        const SizedBox(width: 7),
        Text('MONITOR', style: labelStyle(kDim, 9, letterSpacing: 2.4)),
        const Spacer(),
        InkWell(
          onTap: _openHelp,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(child: Text('?', style: labelStyle(kDim, 13))),
          ),
        ),
        const SizedBox(width: 4),
        InkWell(
          onTap: _nextMode,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
            decoration: BoxDecoration(
              border: Border.all(color: _mode == Mode.live ? kLine : kAmber),
            ),
            child: Text(
              switch (_mode) {
                Mode.live => 'LIVE',
                Mode.replay => 'REPLAY',
                Mode.sim => 'SIM',
              },
              style: labelStyle(_mode == Mode.live ? kDim : kAmber, 8.5,
                  letterSpacing: 1.6),
            ),
          ),
        ),
      ],
    );
  }

  Widget _metric() {
    final value = _engine.ratio;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          value == null ? '—' : value.toStringAsFixed(3),
          style: numStyle(kInk, 52).copyWith(height: 0.95, letterSpacing: -2),
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('RASIO MATA', style: labelStyle(kDim, 8.5, letterSpacing: 2)),
              const SizedBox(height: 3),
              Text('ambang ${_engine.threshold?.toStringAsFixed(3) ?? '—'}',
                  style: numStyle(kDim, 11)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _spark() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SparkChart(
          samples: _engine.history,
          threshold: _engine.threshold,
          now: _engine.elapsed,
          shut: _shut,
          height: 56,
          window: 20,
        ),
        const SizedBox(height: 3),
        Text('20 DETIK TERAKHIR', style: labelStyle(kDim, 7.5, letterSpacing: 1.4)),
      ],
    );
  }

  Widget _stats() {
    final e = _engine;
    return Row(
      children: [
        _stat('SESI', _mmss(e.elapsed)),
        _stat('PERCLOS',
            e.calibrating ? '—' : '${(e.perclos * 100).toStringAsFixed(0)}%'),
        _stat('KEDIP/MNT', e.calibrating ? '—' : '${e.blinkPerMin}'),
        _stat('ALARM', '$_alarms'),
      ],
    );
  }

  Widget _stat(String key, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: numStyle(kInk, 15)),
          const SizedBox(height: 3),
          Text(key, style: labelStyle(kDim, 7.5, letterSpacing: 1.4)),
        ],
      ),
    );
  }

  Widget _actions() {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: _button('DETAIL', _openDetail),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: _button('KALIBRASI ULANG', _recalibrate),
        ),
      ],
    );
  }

  Widget _button(String text, VoidCallback onTap) {
    return SizedBox(
      height: 46,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: kLine),
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          foregroundColor: kInk,
        ),
        onPressed: onTap,
        child: Text(text, style: labelStyle(kInk, 10, letterSpacing: 2.2)),
      ),
    );
  }

  String _mmss(double t) {
    final m = (t ~/ 60).toString().padLeft(2, '0');
    final s = (t % 60).floor().toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _openDetail() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (_) => DetailSheet(
        ratio: _engine.ratio,
        threshold: _engine.threshold,
        longest: _engine.longest,
        perclos: _engine.perclos,
        blinks: _engine.blinkPerMin,
        alarms: _alarms,
        samples: _engine.history,
        now: _engine.elapsed,
        shut: _shut,
      ),
    );
  }

  void _openHelp() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (_) => const HelpSheet(),
    );
  }

  Widget _preview() {
    if (_mode != Mode.live) {
      return EmptyBackdrop(
        label: _mode == Mode.replay ? 'REPLAY  ·  DATA ASLI' : 'SIMULASI',
      );
    }
    final camera = _hub.camera;
    if (camera == null || !camera.value.isInitialized) {
      return Center(
        child: _hub.error == null
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 1.4, color: kDim),
              )
            : Padding(
                padding: const EdgeInsets.all(32),
                child: Text('kamera tidak siap\n${_hub.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: kDim, fontSize: 12)),
              ),
      );
    }
    return Center(child: CameraPreview(camera));
  }

  Widget _scrim() {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            kBg.withValues(alpha: 0.94),
            kBg.withValues(alpha: 0.55),
            kBg.withValues(alpha: 0.30),
            kBg.withValues(alpha: 0.55),
            kBg.withValues(alpha: 0.97),
          ],
          stops: const [0, 0.28, 0.52, 0.72, 1],
        ),
      ),
    );
  }
}
