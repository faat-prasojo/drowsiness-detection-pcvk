import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

/// Random Forest dari notebook (200 pohon, depth 8), dilatih ulang memakai
/// 20 fitur yang bisa dihitung aplikasi. Pohon dibekukan ke JSON; prediksi
/// di sini harus sama dengan `predict_proba` scikit-learn.
class Rf {
  Rf({required this.features, required this.median, required this.trees});

  final List<String> features;
  final Float64List median;
  final List<RfTree> trees;

  int get length => features.length;

  static Future<Rf> load([
    String asset = 'assets/model/rf_ecr_mar_nod.json',
  ]) async {
    final raw = await rootBundle.loadString(asset);
    return Rf.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  factory Rf.fromJson(Map<String, dynamic> j) {
    final feats = (j['features'] as List).cast<String>();
    final med = Float64List.fromList(
      (j['median'] as List).map((e) => (e as num).toDouble()).toList(),
    );
    final trees = [
      for (final t in (j['trees'] as List))
        RfTree.fromJson(t as Map<String, dynamic>),
    ];
    return Rf(features: feats, median: med, trees: trees);
  }

  /// Probabilitas kelas 1 (kantuk) = rata-rata probabilitas daun tiap pohon.
  double pDrowsy(List<double> x) {
    assert(x.length == length, 'butuh $length fitur, dapat ${x.length}');
    final v = List<double>.generate(
      length,
      (i) => i < x.length && x[i].isFinite ? x[i] : median[i],
    );
    var sum = 0.0;
    for (final t in trees) {
      var node = 0;
      while (t.feature[node] != -2) {
        node = v[t.feature[node]] <= t.threshold[node]
            ? t.left[node]
            : t.right[node];
      }
      sum += t.prob[node];
    }
    return sum / trees.length;
  }
}

class RfTree {
  RfTree(this.feature, this.threshold, this.left, this.right, this.prob);

  final Int32List feature;
  final Float64List threshold;
  final Int32List left;
  final Int32List right;
  final Float64List prob;

  factory RfTree.fromJson(Map<String, dynamic> j) {
    Int32List ints(String k) => Int32List.fromList(
      (j[k] as List).map((e) => (e as num).toInt()).toList(),
    );
    Float64List dbl(String k) => Float64List.fromList(
      (j[k] as List).map((e) => (e as num).toDouble()).toList(),
    );
    return RfTree(ints('f'), dbl('t'), ints('l'), ints('r'), dbl('p'));
  }
}
