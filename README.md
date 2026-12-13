# ECR Monitor — Deteksi Kantuk Pengemudi

Aplikasi pemantau kantuk **multimodal**: rasio kelopak mata (ECR), bukaan mulut (MAR), dan
sudut kepala. Kamera membaca wajah, tiga sinyal itu dikalibrasi per pengemudi, lalu status
naik dari AMAN ke HATI-HATI ke BERHENTI sebelum kelopak menutup terlalu lama.

Satu basis kode Flutter untuk **Android, iOS, Web, Windows, macOS, Linux**.

| AMAN | BERHENTI |
|---|---|
| ![aman](docs/screen-aman.png) | ![berhenti](docs/screen-berhenti.png) |

## Cara kerja

```
kamera → ML Kit face detection → kontur mata, kontur bibir, sudut kepala
                                   │
     kalibrasi 5 dtk per pengguna (median + MAD untuk ketiga sinyal)
                                   │
   mata < ambang        mulut > ambang        kepala > ambang
        │                     │                     │
  tutup ≥ 2 dtk        menguap ≥ 1,5 dtk      menunduk ≥ 0,5 dtk
        │                     │                     │
     BERHENTI              HATI-HATI             HATI-HATI
```

Layar menampilkan tiga tingkat keadaan — **AMAN / HATI-HATI / BERHENTI** — dengan satu baris
alasan dari model ("Model menilai kantuk 0.82"), tiga kartu sinyal, dan satu tombol besar
**SAYA SADAR** yang membungkam alarm 20 detik tanpa mematikan pantauan.

Saat BERHENTI, alarm WAV (`assets/audio/alarm.wav`) berbunyi berulang bersama getar. Suara
berhenti saat status kembali AMAN atau tombol SAYA SADAR ditekan.

## Platform

| Platform | LIVE (kamera + deteksi) | REPLAY (data rekaman) | SIM |
|---|---|---|---|
| Android | ya | ya | ya |
| iOS | ya | ya | ya |
| Web / Windows / macOS / Linux | tidak (ML Kit khusus mobile) | **bawaan** | ya |

Di luar Android/iOS aplikasi otomatis memutar **REPLAY**: rekaman ECR asli 120 detik
(`assets/replay.csv`) dari dataset penelitian, jadi semua platform tetap bisa didemokan.

Tombol mode di kanan atas untuk berpindah LIVE / REPLAY / SIM.

## Menjalankan

```bash
flutter pub get
flutter run -d chrome        # web
flutter run -d android       # HP Android
flutter run -d windows       # butuh Visual Studio C++ workload
```

Build:

```bash
flutter build apk --release
flutter build web --release
flutter build windows --release     # butuh VS Build Tools
flutter build ios --release         # harus di macOS + Xcode
```

## Struktur

```
lib/
  main.dart              bootstrap: orientasi, status bar, runApp
  app.dart              MaterialApp + tema
  theme.dart            palet warna + gaya teks
  models.dart           Mode, UiState, Reading, Sample
  engine.dart           ambang adaptif tiga sinyal + aturan alarm
  services/
    signal_hub.dart     sumber sinyal: LIVE (kamera + ML Kit), REPLAY, SIM
  screens/
    monitor_screen.dart layar pemantau (status, sinyal, chart, alarm)
  widgets/
    state_band.dart     blok status besar
    spark_chart.dart    grafik rasio 20/60 detik + garis ambang
    detail_sheet.dart   panel angka teknis
    help_sheet.dart     petunjuk pemakaian
    empty_backdrop.dart latar mode tanpa kamera
assets/replay.csv       rekaman ECR asli untuk mode REPLAY (120 dtk @10 Hz)
test/widget_test.dart   uji tampilan dasar
```

Layar tidak tahu dari mana angka berasal: `SignalHub` yang memilih kamera, rekaman, atau
simulasi, lalu mengirim tiap pembacaan ke `EcrEngine`. Satu sumber kebenaran untuk aturan alarm.

## Batasan

- Bukan ECR persis: penelitian memakai diagonal kelopak dari 68 titik dlib, aplikasi memakai
  rasio tinggi/lebar kontur ML Kit. MAR juga dihitung dari 4 kontur bibir ML Kit, bukan
  landmark 48–68 dlib. Konsep sama, angka tidak sebanding.
- Ambang dihitung saat aplikasi dibuka (kalibrasi 5 detik), bukan dari video alert.
- **Status HATI-HATI (≥50%) dan BERHENTI (≥70%) ditentukan model Random Forest** atas fitur
  10 detik terakhir. Menguap dan menunduk tidak memicu status sendiri — keduanya hanya fitur.
- Satu-satunya pengecualian: mata tertutup ≥ 2 detik tetap BERHENTI sebagai pengaman darurat.
- Model dilatih dari 68 titik dlib; aplikasi memakai ML Kit. Karena itu fitur mentah (piksel,
  ECR dlib) tidak dipakai — hanya besaran relatif yang skalanya sama.
- Di REPLAY hanya sinyal mata yang tersedia (rekaman `assets/replay.csv` berisi ECR), jadi
  kartu MULUT dan KEPALA kosong. SIM memutar ketiga sinyal untuk demo.
- Aplikasi hanya memberi peringatan, bukan menggantikan keputusan pengemudi.

## Penelitian terkait

Proyek ini lahir dari penelitian deteksi kantuk dengan Adaptive ECR pada dataset UTA-RLDD dan
NTHU-DDD (Python, dlib, OpenCV, empat classifier). Ringkasan portofolio: [PORTFOLIO.md](PORTFOLIO.md).
