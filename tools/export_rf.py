"""Ekspor model Random Forest dari notebook ke aplikasi Flutter.

Masukan : features_window_ecr_mar_nod.csv (keluaran sel 33 notebook)
Keluaran: assets/model/rf_ecr_mar_nod.json  +  vektor uji paritas

Pemakaian:
    python tools/export_rf.py [path_csv]
    flutter test test/model_test.dart

Kenapa dilatih ulang, bukan memakai joblib notebook:
joblib dilatih pada 48 fitur dlib (nose_drop piksel, mari_*, ECR dlib).
Aplikasi hanya punya ML Kit, jadi dipakai 20 fitur yang bisa dihitung di HP.
CSV-nya sama, hanya kolomnya dipilih.
"""

import json
import os
import sys

import numpy as np
import pandas as pd
from sklearn.ensemble import RandomForestClassifier
from sklearn.impute import SimpleImputer
from sklearn.metrics import accuracy_score, f1_score, roc_auc_score
from sklearn.model_selection import GroupShuffleSplit
from sklearn.pipeline import Pipeline

FEATURES = [
    "ecr_ratio_thr", "ecr_z_mean", "ecr_z_min",
    "perclos", "blink_count", "blink_rate", "max_close_s", "n_alert",
    "mar_z_mean", "mar_z_max", "yawn_ratio", "yawn_count", "max_yawn_s",
    "pitch_z_mean", "pitch_z_max", "nod_ratio", "nod_count", "max_nod_s",
    "eye_or_yawn_ratio", "any_drowsy_ratio",
]
CFG = dict(
    n_estimators=200, max_depth=8, min_samples_leaf=5,
    class_weight="balanced", random_state=42, n_jobs=-1,
)
OUT = os.path.join("assets", "model", "rf_ecr_mar_nod.json")
PARITY = os.path.join("tools", "parity_vectors.json")


def build():
    csv = sys.argv[1] if len(sys.argv) > 1 else "features_window_ecr_mar_nod.csv"
    df = pd.read_csv(csv)
    X = df[FEATURES].to_numpy(float)
    y = df["y"].to_numpy(int)
    groups = df["subject"].to_numpy()

    # Laporan jujur pada split 70:30 per subjek (sama seperti notebook).
    tr, te = next(GroupShuffleSplit(n_splits=1, test_size=0.30, random_state=42).split(X, y, groups))
    pipe = Pipeline([("imp", SimpleImputer(strategy="median")),
                     ("rf", RandomForestClassifier(**CFG))]).fit(X[tr], y[tr])
    prob = pipe.predict_proba(X[te])[:, 1]
    print("held-out acc %.4f auc %.4f f1 %.4f" % (
        accuracy_score(y[te], pipe.predict(X[te])), roc_auc_score(y[te], prob),
        f1_score(y[te], pipe.predict(X[te]))))

    # Model yang dikirim ke aplikasi dilatih pada seluruh data.
    final = Pipeline([("imp", SimpleImputer(strategy="median")),
                      ("rf", RandomForestClassifier(**CFG))]).fit(X, y)
    imp = final.named_steps["imp"]
    rf = final.named_steps["rf"]

    trees = []
    for est in rf.estimators_:
        t = est.tree_
        val = t.value[:, 0, :]
        trees.append({
            "f": [int(v) for v in t.feature],          # -2 = daun
            "t": [round(float(v), 4) for v in t.threshold],
            "l": [int(v) for v in t.children_left],
            "r": [int(v) for v in t.children_right],
            "p": [round(float(row[1] / max(row.sum(), 1e-9)), 4) for row in val],
        })

    model = {
        "version": 1,
        "algo": "RandomForest",
        "classes": [int(c) for c in rf.classes_],
        "features": FEATURES,
        "median": [round(float(v), 6) for v in imp.statistics_],
        "trees": trees,
    }
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(model, f, separators=(",", ":"))
    print("wrote", OUT, round(os.path.getsize(OUT) / 1e6, 2), "MB,",
          len(trees), "trees")

    # Vektor uji untuk test/model_test.dart: satu normal, satu drowsy, satu tengah.
    rows = []
    for cls in (0, 1):
        i = int(np.where(y == cls)[0][0])
        rows.append({"y": int(y[i]), "x": [round(float(v), 6) for v in X[i]],
                     "p": round(float(final.predict_proba(X[i:i + 1])[0, 1]), 6)})
    drowsy = np.where(y == 1)[0]
    i = int(drowsy[len(drowsy) // 2])
    rows.append({"y": 1, "x": [round(float(v), 6) for v in X[i]],
                 "p": round(float(final.predict_proba(X[i:i + 1])[0, 1]), 6)})
    with open(PARITY, "w", encoding="utf-8") as f:
        json.dump(rows, f, indent=1)
    print("wrote", PARITY)
    print(json.dumps(rows))


if __name__ == "__main__":
    build()
