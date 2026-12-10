# ECR Monitor — Deteksi Kantuk Pengemudi

Aplikasi pemantau kantuk dari **rasio kelopak mata (ECR)**. Kamera membaca wajah, menghitung
perbandingan tinggi/lebar kelopak, lalu memberi peringatan ketika mata menutup terlalu lama.

Satu basis kode Flutter untuk **Android, iOS, Web, Windows, macOS, Linux**.

| AMAN | BERHENTI |
|---|---|
| ![aman](docs/aman.png) | ![berhenti](docs/berhenti.png) |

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
lib/main.dart          mesin, tiga mode, UI, painter (±700 baris)
assets/replay.csv      rekaman ECR asli untuk mode REPLAY (120 dtk @10 Hz)
test/widget_test.dart  uji tampilan dasar
```

## Batasan

- Bukan ECR persis: penelitian memakai diagonal kelopak dari 68 titik dlib, aplikasi memakai
  rasio tinggi/lebar kontur ML Kit. Konsep sama, angka tidak sebanding.
- Ambang dihitung saat aplikasi dibuka (kalibrasi 5 detik), bukan dari video alert.
- Belum memuat model ML; ini aturan penutupan ≥ 2 detik sesuai temuan penelitian.
- Aplikasi hanya memberi peringatan, bukan menggantikan keputusan pengemudi.

## Penelitian terkait

Proyek ini lahir dari penelitian deteksi kantuk dengan Adaptive ECR pada dataset UTA-RLDD dan
NTHU-DDD (Python, dlib, OpenCV, empat classifier). Ringkasan portofolio: [PORTFOLIO.md](PORTFOLIO.md).
