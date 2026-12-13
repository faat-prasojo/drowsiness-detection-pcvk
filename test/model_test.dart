import 'package:ecr_monitor/model/rf.dart';
import 'package:flutter_test/flutter_test.dart';

/// Paritas dengan scikit-learn: probabilitas Dart harus sama dengan
/// `predict_proba` Python untuk vektor yang sama.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Random Forest Dart == scikit-learn', () async {
    final m = await Rf.load();
    final cases = <(List<double>, double)>[
      (
        [
          1.040865,
          0.510287,
          -1.616073,
          0.15,
          2.0,
          12.03,
          0.601,
          0.0,
          0.609665,
          2.078154,
          0.0,
          0.0,
          0.0,
          0.035322,
          0.793591,
          0.0,
          0.0,
          0.0,
          0.15,
          0.15,
        ],
        0.082282,
      ),
      (
        [
          0.973513,
          -0.455224,
          -2.824644,
          0.68,
          12.0,
          72.17,
          1.235,
          0.0,
          0.997462,
          2.639912,
          0.0,
          0.0,
          0.0,
          -0.119604,
          1.162326,
          0.0333,
          0.0,
          0.234,
          0.68,
          0.69,
        ],
        0.491470,
      ),
      (
        [
          1.013362,
          0.103926,
          -2.655472,
          0.3885,
          5.0,
          30.1,
          0.265,
          0.0,
          3.655931,
          10.96653,
          0.3818,
          1.0,
          3.146,
          -1.377807,
          1.389644,
          0.0,
          0.0,
          0.0,
          0.6655,
          0.6655,
        ],
        0.750141,
      ),
    ];
    for (final (x, expected) in cases) {
      expect(m.pDrowsy(x), closeTo(expected, 1e-4));
    }
  });
}
