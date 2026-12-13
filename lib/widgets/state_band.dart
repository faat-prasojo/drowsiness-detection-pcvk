import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// Blok status besar yang harus terbaca sekilas dari jarak lengan.
class StateBand extends StatelessWidget {
  const StateBand({
    super.key,
    required this.state,
    required this.title,
    required this.action,
    required this.progress,
  });

  final UiState state;
  final String title;
  final String action;

  /// 0..1 = seberapa dekat ke batas 2 detik penutupan.
  final double progress;

  Color get _color => switch (state) {
    UiState.alert => kRed,
    UiState.warn || UiState.calib => kAmber,
    UiState.away => kDim,
    _ => kInk,
  };

  @override
  Widget build(BuildContext context) {
    final c = _color;
    final strong = state == UiState.alert || state == UiState.warn;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
      width: double.infinity,
      decoration: BoxDecoration(
        color: strong ? c.withValues(alpha: 0.10) : Colors.transparent,
        border: Border.all(color: strong ? c.withValues(alpha: 0.75) : kLine),
      ),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('STATUS', style: labelStyle(kDim, 8, letterSpacing: 2.4)),
          const SizedBox(height: 10),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 220),
            style: labelStyle(
              c,
              46,
              letterSpacing: 1.0,
              weight: FontWeight.w700,
            ),
            child: Text(title, maxLines: 2, softWrap: true),
          ),
          const SizedBox(height: 10),
          Text(
            action,
            maxLines: 3,
            style: labelStyle(
              kInk.withValues(alpha: state == UiState.away ? 0.55 : 0.78),
              12.5,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 16),
          // progres penutupan menuju 2 detik
          ClipRect(
            child: Container(
              height: 3,
              color: kLine,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: progress.clamp(0.0, 1.0),
                child: ColoredBox(color: c),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
