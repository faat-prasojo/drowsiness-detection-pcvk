/// Sumber sinyal.
enum Mode { live, replay, sim }

/// Keadaan yang ditampilkan ke pengemudi.
enum UiState { calib, safe, warn, alert, away }

/// Satu pembacaan multimodal pada satu frame.
///
/// [ecr] rasio kelopak mata, [mar] rasio bukaan mulut, [pitch] sudut kepala
/// (derajat, positif = menunduk pada ML Kit). Null berarti sinyal tidak
/// tersedia di frame itu.
class Reading {
  const Reading({
    this.ecr,
    this.mar,
    this.pitch,
    this.eyeProb = false,
    required this.dt,
  });

  final double? ecr;
  final double? mar;
  final double? pitch;

  /// true = [ecr] adalah probabilitas mata terbuka (0..1) dari ML Kit,
  /// bukan rasio tinggi/lebar kontur.
  final bool eyeProb;
  final double dt;

  bool get hasFace => ecr != null;
}

/// Satu titik deret rasio mata, untuk grafik.
class Sample {
  const Sample(this.t, this.v);
  final double t;
  final double v;
}
