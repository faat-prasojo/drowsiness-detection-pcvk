import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import 'spark_chart.dart';

/// Panel teknis yang dibuka dari tombol DETAIL.
///
/// Semua angka yang tidak dibutuhkan saat mengemudi dikumpulkan di sini,
/// sehingga layar utama tetap terbaca sekilas.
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
    required this.mar,
    required this.marBase,
    required this.pitch,
    required this.pitchBase,
    required this.yawns,
    required this.nods,
    required this.frames,
    required this.faces,
    required this.cameraFaces,
    required this.noEye,
    this.prob,
    this.error,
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
  final double? mar;
  final double? marBase;
  final double? pitch;
  final double? pitchBase;
  final int yawns;
  final int nods;
  final int frames;
  final int faces;
  final int cameraFaces;
  final int noEye;
  final double? prob;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'DETAIL TEKNIS',
                    style: labelStyle(
                      kInk,
                      12,
                      letterSpacing: 3,
                      weight: FontWeight.w700,
                    ),
                  ),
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
              const SizedBox(height: 16),
              _group('MATA'),
              _row('RASIO', ratio?.toStringAsFixed(3) ?? '—'),
              _row('AMBANG', threshold?.toStringAsFixed(3) ?? '—'),
              _row('PENUTUPAN TERLAMA', '${longest.toStringAsFixed(2)} dtk'),
              _row('PERCLOS 60 DTK', '${(perclos * 100).toStringAsFixed(0)}%'),
              _row('KEDIP / MENIT', '$blinks'),
              const SizedBox(height: 8),
              _group('MULUT'),
              _row('RASIO BUKAAN', mar?.toStringAsFixed(3) ?? '—'),
              _row('DASAR', marBase?.toStringAsFixed(3) ?? '—'),
              _row('MENGUAP / 2 MNT', '$yawns'),
              const SizedBox(height: 8),
              _group('KEPALA'),
              _row(
                'SUDUT',
                pitch == null ? '—' : '${pitch!.toStringAsFixed(1)}°',
              ),
              _row(
                'DASAR',
                pitchBase == null ? '—' : '${pitchBase!.toStringAsFixed(1)}°',
              ),
              _row('ANGGUK / 1 MNT', '$nods'),
              const SizedBox(height: 8),
              _row('ALARM SESI', '$alarms'),
              const SizedBox(height: 8),
              _group('MODEL'),
              _row(
                'PROBABILITAS KANTUK',
                prob == null ? '—' : '${(prob! * 100).toStringAsFixed(0)}%',
              ),
              _row('AMBANG STATUS', 'HATI-HATI 55% · BERHENTI 85%'),
              const SizedBox(height: 8),
              _group('KAMERA'),
              _row('FRAME MASUK', '$frames'),
              _row('WAJAH TERDETEKSI', '$faces'),
              _row('WAJAH (KAMERA)', '$cameraFaces'),
              _row('MATA TANPA DATA', '$noEye'),
              if (error != null) ...[
                const SizedBox(height: 6),
                Text(error!, style: labelStyle(kRed, 9.5, letterSpacing: 0.2)),
              ],
              const SizedBox(height: 14),
              Text(
                '60 DETIK TERAKHIR',
                style: labelStyle(kDim, 7.5, letterSpacing: 1.4),
              ),
              const SizedBox(height: 4),
              SparkChart(
                samples: samples,
                threshold: threshold,
                now: now,
                shut: shut,
                height: 84,
              ),
              const SizedBox(height: 14),
              Text(
                'Rasio mata = tinggi ÷ lebar kelopak. Rasio mulut = jarak '
                'bibir ÷ lebar mulut. Ketiganya dikalibrasi 5 detik di awal; '
                'mata tertutup 2 detik, menguap 1,5 detik, atau kepala '
                'menunduk 0,5 detik menaikkan status.',
                style: labelStyle(kDim, 9.5, letterSpacing: 0.2),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _group(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: labelStyle(kInk, 9, letterSpacing: 2.4)),
    );
  }

  Widget _row(String key, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(key, style: labelStyle(kDim, 9, letterSpacing: 1.6)),
          ),
          Text(value, style: numStyle(kInk, 13)),
        ],
      ),
    );
  }
}
