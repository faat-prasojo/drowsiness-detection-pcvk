import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// Grafik rasio mata 60 detik terakhir + garis ambang.
class SparkChart extends StatelessWidget {
  const SparkChart({
    super.key,
    required this.samples,
    required this.threshold,
    required this.now,
    required this.shut,
    this.height = 64,
    this.showLabels = true,
    this.window = 60,
  });

  final List<Sample> samples;
  final double? threshold;
  final double now;
  final bool shut;
  final double height;
  final bool showLabels;

  /// Lebar jendela waktu yang digambar, dalam detik.
  final double window;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SparkPainter(
          samples: samples,
          threshold: threshold,
          now: now,
          shut: shut,
          showLabels: showLabels,
          window: window,
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter({
    required this.samples,
    required this.threshold,
    required this.now,
    required this.shut,
    required this.showLabels,
    required this.window,
  });

  final List<Sample> samples;
  final double? threshold;
  final double now;
  final bool shut;
  final bool showLabels;
  final double window;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = kLine
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    if (threshold != null) {
      final y = _y(threshold!, size);
      final dash = Paint()
        ..color = kAmber.withValues(alpha: 0.55)
        ..strokeWidth = 1;
      for (var x = 0.0; x < size.width; x += 6) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 3, size.width), y),
          dash,
        );
      }
      if (showLabels) {
        final tp = TextPainter(
          text: TextSpan(
            text: 'AMBANG',
            style: TextStyle(
              color: kAmber.withValues(alpha: 0.6),
              fontSize: 7,
              letterSpacing: 2,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(0, y - tp.height - 2));
      }
    }

    if (samples.length < 2) return;
    final line = Path();
    final area = Path();
    for (var i = 0; i < samples.length; i++) {
      final s = samples[i];
      final x = size.width - (now - s.t) / window * size.width;
      final y = _y(s.v, size);
      if (i == 0) {
        line.moveTo(x, y);
        area.moveTo(x, size.height);
        area.lineTo(x, y);
      } else {
        line.lineTo(x, y);
        area.lineTo(x, y);
      }
    }
    area
      ..lineTo(
        size.width - (now - samples.last.t) / window * size.width,
        size.height,
      )
      ..close();

    final base = shut ? kRed : kInk;
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [base.withValues(alpha: 0.13), base.withValues(alpha: 0.0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = base
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
  }

  double _y(double v, Size size) {
    const lo = 0.1, hi = 0.6;
    final t = ((v - lo) / (hi - lo)).clamp(0.0, 1.0);
    return size.height - t * size.height;
  }

  @override
  bool shouldRepaint(_SparkPainter old) => true;
}
