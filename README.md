# ECR Monitor — Deteksi Kantuk Pengemudi

Aplikasi pemantau kantuk dari **rasio kelopak mata (ECR)**. Kamera membaca wajah, menghitung
perbandingan tinggi/lebar kelopak, lalu memberi peringatan ketika mata menutup terlalu lama.

Satu basis kode Flutter untuk **Android, iOS, Web, Windows, macOS, Linux**.

| AMAN | BERHENTI |
|---|---|
| ![aman](docs/screen-aman.png) | ![berhenti](docs/screen-berhenti.png) |

## Cara kerja

```
kamera → ML Kit face detection → kontur kelopak → rasio tinggi/lebar
                                                        │
                           kalibrasi 5 dtk: median − max(2·MAD, 0,03)
                                                        │
                          rasio < ambang → akumulasi durasi menutup
                                                        │
                 ≥ 2 dtk → BERHENTI (alarm + getar) · 0,1–0,4 dtk → kedipan
```

Layar menampilkan tiga tingkat keadaan — **AMAN / HATI-HATI / BERHENTI** — sehingga bisa dibaca
sekilas saat mengemudi. Sesi juga mencatat perclos, laju kedipan, dan jumlah alarm.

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
  models.dart           Mode, UiState, Sample
  engine.dart           ambang adaptif + aturan penutupan 2 detik
  services/
    signal_hub.dart     sumber sinyal: LIVE (kamera + ML Kit), REPLAY, SIM
  screens/
    monitor_screen.dart layar pemantau (status, metrik, chart, alarm)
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
  rasio tinggi/lebar kontur ML Kit. Konsep sama, angka tidak sebanding.
- Ambang dihitung saat aplikasi dibuka (kalibrasi 5 detik), bukan dari video alert.
- Belum memuat model ML; ini aturan penutupan ≥ 2 detik sesuai temuan penelitian.
- Aplikasi hanya memberi peringatan, bukan menggantikan keputusan pengemudi.

## Penelitian terkait

Proyek ini lahir dari penelitian deteksi kantuk dengan Adaptive ECR pada dataset UTA-RLDD dan
NTHU-DDD (Python, dlib, OpenCV, empat classifier). Ringkasan portofolio: [PORTFOLIO.md](PORTFOLIO.md).
