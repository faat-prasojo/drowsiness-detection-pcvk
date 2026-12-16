"""Menghitung tabel ambang probabilitas untuk status HATI-HATI / BERHENTI.

Model: Random Forest 20 fitur, split 70:30 per subjek (sama dengan tools/export_rf.py).
Data : features_window_ecr_mar_nod.csv (keluaran sel 33 notebook).

Hasil yang dipakai di aplikasi (lib/engine.dart):
- HATI-HATI : probabilitas >= 0.50  (sama dengan bawaan sklearn .predict() dan
              titik Youden optimum pada data uji: 0.499)
- BERHENTI  : probabilitas >= 0.70  (pilihan kebijakan: precision 0.82, recall 0.51)

Pemakaian:
    python tools/threshold_table.py [path_csv]
"""

import sys

import numpy as np
import pandas as pd
from sklearn.ensemble import RandomForestClassifier
from sklearn.impute import SimpleImputer
from sklearn.metrics import precision_recall_curve, roc_curve
from sklearn.model_selection import GroupShuffleSplit
from sklearn.pipeline import Pipeline

FEATURES = [
    "ecr_ratio_thr", "ecr_z_mean", "ecr_z_min",
    "perclos", "blink_count", "blink_rate", "max_close_s", "n_alert",
    "mar_z_mean", "mar_z_max", "yawn_ratio", "yawn_count", "max_yawn_s",
    "pitch_z_mean", "pitch_z_max", "nod_ratio", "nod_count", "max_nod_s",
    "eye_or_yawn_ratio", "any_drowsy_ratio",
]


def main():
    csv = sys.argv[1] if len(sys.argv) > 1 else "features_window_ecr_mar_nod.csv"
    df = pd.read_csv(csv)
    X = df[FEATURES].to_numpy(float)
    y = df["y"].to_numpy(int)
    groups = df["subject"].to_numpy()

    tr, te = next(
        GroupShuffleSplit(n_splits=1, test_size=0.30, random_state=42).split(X, y, groups)
    )
    pipe = Pipeline([
        ("imp", SimpleImputer(strategy="median")),
        ("rf", RandomForestClassifier(
            n_estimators=200, max_depth=8, min_samples_leaf=5,
            class_weight="balanced", random_state=42)),
    ]).fit(X[tr], y[tr])
    p = pipe.predict_proba(X[te])[:, 1]

    fpr, tpr, thr = roc_curve(y[te], p)
    j = tpr - fpr
    print("Youden J terbaik : thr=%.3f  J=%.3f  (TPR %.3f, FPR %.3f)"
          % (thr[j.argmax()], j.max(), tpr[j.argmax()], fpr[j.argmax()]))
    prec, rec, pt = precision_recall_curve(y[te], p)
    f1 = 2 * prec * rec / np.maximum(prec + rec, 1e-9)
    print("F1 terbaik       : thr=%.3f  F1=%.3f"
          % (pt[f1[:-1].argmax()], f1[:-1].max()))

    print("\nthr  alert  prec   recall")
    for th in (0.40, 0.50, 0.60, 0.70, 0.80):
        pred = p >= th
        tp = ((pred) & (y[te] == 1)).sum()
        fp = ((pred) & (y[te] == 0)).sum()
        fn = ((~pred) & (y[te] == 1)).sum()
        print("%.2f %.3f  %.3f  %.3f" % (
            th, pred.mean(),
            tp / max(tp + fp, 1), tp / max(tp + fn, 1)))


if __name__ == "__main__":
    main()
