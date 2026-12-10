import 'package:flutter/material.dart';

import '../theme.dart';

/// Petunjuk singkat pemakaian, dibuka dari tombol "?".
class HelpSheet extends StatelessWidget {
  const HelpSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('CARA PAKAI',
                style: labelStyle(kInk, 12,
                    letterSpacing: 3, weight: FontWeight.w700)),
            const SizedBox(height: 18),
            _step('1', 'Pasang HP menghadap wajah, jarak 40–60 cm.'),
            _step('2', 'Saat KALIBRASI, buka mata dan lihat kamera 5 detik.'),
            _step('3',
                'Saat berkendara: putih = aman, kuning = hati-hati, merah = berhenti.'),
            const SizedBox(height: 6),
            Text(
              'Aplikasi hanya memberi peringatan. Keselamatan tetap di tangan pengemudi.',
              style: labelStyle(kDim, 9.5, letterSpacing: 0.2),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: kLine),
                  shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.zero),
                ),
                onPressed: () => Navigator.pop(context),
                child: Text('MENGERTI', style: labelStyle(kInk, 10, letterSpacing: 2.4)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _step(String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(number, style: numStyle(kAmber, 12)),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: labelStyle(kInk, 11, letterSpacing: 0.2))),
        ],
      ),
    );
  }
}
