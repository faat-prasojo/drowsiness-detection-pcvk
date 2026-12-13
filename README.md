# ECR Monitor — Deteksi Kantuk Pengemudi

![ECR Monitor](assets/icon/app_icon.png)

Aplikasi pemantau kantuk **multimodal**: rasio kelopak mata (ECR), bukaan mulut
(MAR), dan sudut kepala. Kamera membaca wajah, tiga sinyal itu dikalibrasi per
pengemudi, lalu model Random Forest memutuskan status **AMAN / HATI-HATI /
BERHENTI**.

Satu basis kode Flutter untuk **Android, iOS, Web, Windows, macOS, Linux**.

| AMAN | HATI-HATI | BERHENTI |
|---|---|---|
| ![aman](docs/shot-aman.png) | ![hati-hati](docs/shot-hati.png) | ![berhenti](docs/shot-berhenti.png) |

## Cara kerja

```
kamera → ML Kit face detection → kontur mata, kontur bibir, sudut kepala
                                   │
        kalibrasi 5 dtk per pengguna (median + MAD, tiga sinyal)
                                   │
         fitur jendela 10 dtk: z-score, rasio ambang, perclos,
         jumlah kedipan / menguap / angguk
                                   │
                 Random Forest (200 pohon, 20 fitur)
                                   │
     probabilitas ≥ 0,50 → HATI-HATI   ≥ 0,70 → BERHENTI
```

Status ditentukan model. Satu pengecualian: **mata tertutup ≥ 2 detik** tetap
BERHENTI sebagai pengaman darurat.

Saat BERHENTI, alarm WAV (`assets/audio/alarm.wav`) berbunyi berulang bersama
getar. Tombol **SAYA SADAR** membungkam suara 20 detik tanpa mematikan pantauan.

## Model

- **Random Forest** 200 pohon, depth 8, dilatih pada
  `features_window_ecr_mar_nod.csv` dari eksperimen skripsi (2.300 jendela,
  22 subjek NTHU-DDD).
- 20 fitur yang bisa dihitung aplikasi: z-score mata/mulut/kepala, rasio
  terhadap ambang, perclos, jumlah kedipan, episode menguap dan mengangguk.
- Hasil uji 70:30 per subjek: **akurasi 71,9% · AUC 0,780 · F1 0,749**.
- Bobot dibekukan ke `assets/model/rf_ecr_mar_nod.json`; `test/model_test.dart`
  memastikan output Dart sama dengan `predict_proba` scikit-learn (selisih
  < 1e-4).

Fitur mentah dlib (piksel `nose_drop`, ECR dlib, bibir dalam) tidak dipakai
karena aplikasi memakai ML Kit; hanya besaran yang skalanya setara.

## Platform

| Platform | LIVE (kamera + deteksi) | REPLAY (data rekaman) | SIM |
|---|---|---|---|
| Android | ya | ya | ya |
| iOS | ya | ya | ya |
| Web / Windows / macOS / Linux | tidak (ML Kit khusus mobile) | **bawaan** | ya |

Di luar Android/iOS aplikasi otomatis memutar **REPLAY**: rekaman ECR asli 120
detik (`assets/replay.csv`). Rekaman itu hanya berisi sinyal mata, jadi kartu
MULUT dan KEPALA menampilkan `—`. **SIM** memutar ketiga sinyal untuk demo.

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

Ikon launcher dibuat dari `assets/icon/app_icon.png`:

```bash
dart run flutter_launcher_icons
```

## Struktur

```
lib/
  main.dart              bootstrap: orientasi, status bar, runApp
  app.dart               MaterialApp + tema
  theme.dart             palet warna + gaya teks
  models.dart            Mode, UiState, Reading, Sample
  engine.dart            kalibrasi tiga sinyal, fitur 10 dtk, status
  model/
    rf.dart              Random Forest dari JSON + inferensi
  services/
    signal_hub.dart      sumber sinyal: LIVE (kamera + ML Kit), REPLAY, SIM
    alarm.dart           pemutar alarm WAV berulang
  screens/
    monitor_screen.dart  layar pemantau (status, sinyal, chart, alarm)
  widgets/
    state_band.dart      blok status besar
    spark_chart.dart     grafik rasio 20/60 detik + garis ambang
    detail_sheet.dart    panel angka teknis + probabilitas model
    help_sheet.dart      petunjuk pemakaian
    empty_backdrop.dart  latar mode tanpa kamera
assets/
  replay.csv             rekaman ECR asli untuk REPLAY (120 dtk @10 Hz)
  model/                 bobot Random Forest (JSON)
  audio/alarm.wav        alarm dua nada
  icon/                  ikon aplikasi + mark untuk header
test/                    uji engine, paritas model, tampilan
```

Layar tidak tahu dari mana angka berasal: `SignalHub` yang memilih kamera,
rekaman, atau simulasi, lalu mengirim tiap pembacaan ke `EcrEngine`. Satu
sumber kebenaran untuk fitur dan status.

## Batasan

- Bukan ECR persis: penelitian memakai diagonal kelopak dari 68 titik dlib,
  aplikasi memakai probabilitas mata terbuka dan kontur ML Kit. Konsep sama,
  angka tidak sebanding.
- Ambang dan statistik kalibrasi dihitung saat aplikasi dibuka (5 detik), bukan
  dari video alert.
- Akurasi model 71,9% berarti sebagian HATI-HATI adalah false alarm; karena itu
  aturan mata 2 detik tetap dipertahankan.
- Di REPLAY hanya sinyal mata yang tersedia.
- Aplikasi hanya memberi peringatan, bukan menggantikan keputusan pengemudi.

## Penelitian terkait

Proyek ini lahir dari penelitian deteksi kantuk dengan Adaptive ECR pada dataset
UTA-RLDD dan NTHU-DDD (Python, dlib, OpenCV, empat classifier). Ringkasan
portofolio: [PORTFOLIO.md](PORTFOLIO.md).
