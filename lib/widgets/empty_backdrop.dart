import 'package:flutter/material.dart';

import '../theme.dart';

/// Latar untuk mode tanpa kamera (REPLAY / SIM): kisi tipis + bingkai sudut.
class EmptyBackdrop extends StatelessWidget {
  const EmptyBackdrop({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _BackdropPainter(label),
      child: const SizedBox.expand(),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.label);
  final String label;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = kBg);

    final grid = Paint()
      ..color = kInk.withValues(alpha: 0.045)
      ..strokeWidth = 1;
    for (var i = 1; i < 8; i++) {
      final y = size.height * i / 8;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    const m = 18.0, len = 18.0;
    final frame = Paint()
      ..color = kDim.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    canvas.drawLine(const Offset(m, m), const Offset(m + len, m), frame);
    canvas.drawLine(const Offset(m, m), const Offset(m, m + len), frame);
    canvas.drawLine(
      Offset(size.width - m, m),
      Offset(size.width - m - len, m),
      frame,
    );
    canvas.drawLine(
      Offset(size.width - m, m),
      Offset(size.width - m, m + len),
      frame,
    );

    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Color(0xFF9AA2AA),
          fontSize: 8,
          letterSpacing: 3.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(size.width / 2 - tp.width / 2, m + 40));
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.label != label;
}
