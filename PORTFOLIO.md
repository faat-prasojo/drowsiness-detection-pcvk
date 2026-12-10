# ECR MONITOR

Driver drowsiness monitor / mobile app / 2026

![aman](docs/screen-aman.png)
![berhenti](docs/screen-berhenti.png)

## The story behind it

Kantuk adalah penyebab kecelakaan yang paling sulit terlihat — tidak ada suara, tidak ada getaran,
hanya kelopak mata yang makin lama makin sering menutup. Penelitian saya sebelumnya menghitung
**Eye Characteristic Ratio (ECR)** dari 68 titik wajah dan menunjukkan bahwa nilai ECR per frame
tidak cukup membedakan pengemudi segar dan mengantuk (selisih median hanya 0,026). Yang benar-benar
memisahkan adalah **durasi penutupan mata**: pada data uji, 69% video mengantuk terdeteksi lewat
aturan ini sementara video segar hanya 12% salah terdeteksi.

ECR Monitor adalah usaha membawa temuan itu keluar dari notebook. Aplikasi membaca kamera depan,
menghitung rasio kelopak secara langsung, mengkalibrasi ambang per pengguna selama 5 detik, lalu
memberi peringatan bertingkat — AMAN, HATI-HATI, BERHENTI — dengan alarm suara dan getar.
Antarmuka sengaja dibuat seperti alat ukur: satu angka besar, tiga tingkat keadaan, tanpa menu
berlapis, supaya bisa dibaca sekilas sambil berkendara.

Karena deteksi wajah di perangkat (ML Kit) hanya tersedia di Android dan iOS, aplikasi menyediakan
mode **REPLAY** yang memutar rekaman ECR asli dari dataset penelitian. Dengan begitu aplikasi tetap
berjalan dan bisa didemokan di web maupun desktop tanpa kamera.

## What I did

- Merancang alur pengukuran: kamera → kontur kelopak → rasio → ambang adaptif → aturan penutupan.
- Membangun tiga mode (LIVE / REPLAY / SIM) dengan deteksi kemampuan platform otomatis.
- Memecah aplikasi per tanggung jawab: mesin aturan, sumber sinyal, layar, dan widget — bukan satu
  file monolit.
- Mendesain antarmuka tiga tingkat keadaan, progress penutupan menuju 2 detik, sparkline 20 detik,
  perclos, laju kedipan, dan pencatatan alarm per sesi.
- Menyiapkan aset rekaman ECR nyata dari dataset untuk mode REPLAY.
- Menguji: `flutter analyze` bersih, widget test lulus, build APK dan web berhasil, tangkapan layar
  diverifikasi pada lebar 390 px.

## Technologies used

Flutter · Dart · Google ML Kit (face detection) · Camera · Computer Vision · ECR (eye aspect ratio)
· Adaptive thresholding · Python (penelitian) · dlib · OpenCV · scikit-learn

## Catatan

Aplikasi ini prototipe penelitian, bukan alat medis atau perangkat keselamatan bersertifikat.
