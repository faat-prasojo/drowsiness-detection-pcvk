import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import 'spark_chart.dart';

/// Panel teknis yang dibuka dari tombol DETAIL.
///
/// Semua angka yang tidak dibutuhkan saat mengemudi dikumpulkan di sini,
/// sehingga layar utama tetap bisa dibaca sekilas.
class DetailSheet extends StatelessWidget {
  const DetailSheet({
    super.key,
    required this.ratio,
    required this.threshold,
    required this.longest,
    required this.perclos,
    required this.blinks,
    required this.alarms,
    required this.samples,
    required this.now,
    required this.shut,
  });

  final double? ratio;
  final double? threshold;
  final double longest;
  final double perclos;
  final int blinks;
  final int alarms;
  final List<Sample> samples;
  final double now;
  final bool shut;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('DETAIL TEKNIS',
                    style: labelStyle(kInk, 12,
                        letterSpacing: 3, weight: FontWeight.w700)),
                const Spacer(),
                InkWell(
                  onTap: () => Navigator.pop(context),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Text('TUTUP', style: labelStyle(kDim, 9)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _row('RASIO MATA', ratio?.toStringAsFixed(3) ?? '—'),
            _row('AMBANG', threshold?.toStringAsFixed(3) ?? '—'),
            _row('PENUTUPAN TERLAMA', '${longest.toStringAsFixed(2)} dtk'),
            _row('PERCLOS 60 DTK', '${(perclos * 100).toStringAsFixed(0)}%'),
            _row('KEDIP / MENIT', '$blinks'),
            _row('ALARM SESI', '$alarms'),
            const SizedBox(height: 12),
            Text('60 DETIK TERAKHIR', style: labelStyle(kDim, 7.5, letterSpacing: 1.4)),
            const SizedBox(height: 4),
            SparkChart(
              samples: samples,
              threshold: threshold,
              now: now,
              shut: shut,
              height: 90,
            ),
            const SizedBox(height: 14),
            Text(
              'Rasio = tinggi ÷ lebar kelopak. Ambang dihitung dari 5 detik '
              'kalibrasi; mata dianggap menutup bila rasio di bawah ambang.',
              style: labelStyle(kDim, 9.5, letterSpacing: 0.2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String key, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(child: Text(key, style: labelStyle(kDim, 9, letterSpacing: 1.6))),
          Text(value, style: numStyle(kInk, 14)),
        ],
      ),
    );
  }
}
