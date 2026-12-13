import 'package:flutter/material.dart';

import '../theme.dart';

/// Petunjuk singkat pemakaian, dibuka dari tombol "?".
class HelpSheet extends StatelessWidget {
  const HelpSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CARA PAKAI',
                style: labelStyle(
                  kInk,
                  12,
                  letterSpacing: 3,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 18),
              _step('1', 'Pasang HP menghadap wajah, jarak 40–60 cm.'),
              _step(
                '2',
                'Saat KALIBRASI, lihat lurus ke kamera 5 detik dengan mata seperti biasa.',
              ),
              _step(
                '3',
                'Saat berkendara: putih = aman, kuning = hati-hati, merah = berhenti.',
              ),
              _step(
                '4',
                'Kalau alarm berbunyi, tekan SAYA SADAR untuk membungkam suara 20 detik. Pantauan tetap jalan.',
              ),
              const SizedBox(height: 4),
              Text('MODE', style: labelStyle(kDim, 8, letterSpacing: 2)),
              const SizedBox(height: 8),
              _step('·', 'LIVE: kamera langsung. Hanya Android dan iOS.'),
              _step(
                '·',
                'REPLAY: memutar rekaman ECR 120 detik dari dataset; hanya sinyal mata yang ada.',
              ),
              _step(
                '·',
                'SIM: simulasi ketiga sinyal (mata, mulut, kepala) untuk demo.',
              ),
              const SizedBox(height: 4),
              Text(
                'YANG DIPANTAU',
                style: labelStyle(kDim, 8, letterSpacing: 2),
              ),
              const SizedBox(height: 8),
              _step(
                '·',
                'Status HATI-HATI (≥50%) dan BERHENTI (≥70%) sepenuhnya dari model Random Forest atas fitur 10 detik terakhir.',
              ),
              _step(
                '·',
                'Mata tertutup 2 detik tetap BERHENTI sebagai pengaman darurat.',
              ),
              _step(
                '·',
                'Menguap dan menunduk tidak memicu status sendiri; keduanya jadi fitur untuk model.',
              ),
              const SizedBox(height: 6),
              Text(
                'Aplikasi hanya memberi peringatan. Keselamatan tetap di tangan pengemudi.',
                style: labelStyle(kDim, 9.5, letterSpacing: 0.2),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: kLine),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.zero,
                    ),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'MENGERTI',
                    style: labelStyle(kInk, 10, letterSpacing: 2.4),
                  ),
                ),
              ),
            ],
          ),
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
          Expanded(
            child: Text(text, style: labelStyle(kInk, 11, letterSpacing: 0.2)),
          ),
        ],
      ),
    );
  }
}
