/// Sumber sinyal rasio mata.
enum Mode { live, replay, sim }

/// Keadaan yang ditampilkan ke pengemudi.
enum UiState { calib, safe, warn, alert, away }

/// Satu pembacaan rasio mata pada detik ke-[t].
class Sample {
  const Sample(this.t, this.v);
  final double t;
  final double v;
}
