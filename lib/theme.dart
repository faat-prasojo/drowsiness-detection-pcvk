import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Palet instrumen: hampir hitam, satu aksen amber, satu alarm merah.
const kBg = Color(0xFF0A0B0C);
const kPanel = Color(0xFF121416);
const kLine = Color(0xFF23272B);
const kInk = Color(0xFFECE9E4);
const kDim = Color(0xFF7D858D);
const kAmber = Color(0xFFD9A441);
const kRed = Color(0xFFE2503F);

/// Label kecil berhuruf jarak lebar (EYEBROW).
TextStyle labelStyle(
  Color color,
  double size, {
  double letterSpacing = 1,
  FontWeight weight = FontWeight.w500,
}) {
  return TextStyle(
    color: color,
    fontSize: size,
    letterSpacing: letterSpacing,
    fontWeight: weight,
    fontFeatures: const [ui.FontFeature.tabularFigures()],
  );
}

/// Angka monospace + tabular supaya tidak bergeser saat berubah.
TextStyle numStyle(
  Color color,
  double size, {
  FontWeight weight = FontWeight.w500,
}) {
  return TextStyle(
    color: color,
    fontSize: size,
    fontFamily: 'monospace',
    fontWeight: weight,
    fontFeatures: const [ui.FontFeature.tabularFigures()],
  );
}
