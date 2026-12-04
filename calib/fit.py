"""Fit the calibration models on the TRAINING corners only.

Models (T in deg C):
  proposed   : T = a0 + a1*R + a2*R^2 + b*P
  no_P       : T = a0 + a1*R + a2*R^2                  (ratio-only, 2nd order)
  interact   : T = a0 + a1*R + a2*R^2 + b*P + c*R*P
  linear_R   : T = a0 + a1*R                           (ablation)
Least squares on standardized features; coefficients are converted back to
raw units. The condition number of the scaled design matrix is reported.
"""
import json
import os
import numpy as np
import common as C

FEATURES = {
    "proposed": ["1", "R", "R2", "P"],
    "no_P": ["1", "R", "R2"],
    "interact": ["1", "R", "R2", "P", "RP"],
    "linear_R": ["1", "R"],
}


def design(df, names):
    R = df.R.values
    P = df.P.values
    cols = {"1": np.ones(len(df)), "R": R, "R2": R * R, "P": P, "RP": R * P}
    return np.column_stack([cols[n] for n in names])


def fit_model(df, names):
    X = design(df, names)
    y = df.temp_C.values.astype(float)
    mu = X.mean(axis=0)
    sd = X.std(axis=0)
    mu[0], sd[0] = 0.0, 1.0            # keep the intercept column as-is
    Xs = (X - mu) / sd
    cond = np.linalg.cond(Xs)
    beta_s, *_ = np.linalg.lstsq(Xs, y, rcond=None)
    beta = beta_s / sd
    beta[0] = beta_s[0] - np.sum(beta_s[1:] * mu[1:] / sd[1:])
    return dict(names=names, beta=beta.tolist(), cond=float(cond))


def predict(model, df):
    return design(df, model["names"]) @ np.array(model["beta"])


def main():
    df = C.load_sweep()
    train, test = C.split(df)
    print(f"train rows={len(train)} test rows={len(test)} NR_NOM={int(df.NR_NOM.iloc[0])}")
    out = {}
    for name, names in FEATURES.items():
        m = fit_model(train, names)
        resid = predict(m, train) - train.temp_C.values
        m["train_rmse"] = float(np.sqrt(np.mean(resid ** 2)))
        out[name] = m
        print(f"{name:10s} cond={m['cond']:.2e} train_RMSE={m['train_rmse']:.4f} C  beta={np.array(m['beta'])}")
    out["meta"] = dict(NR_NOM=int(df.NR_NOM.iloc[0]), F_CLK=C.F_CLK,
                       WINDOW_CYC=C.WINDOW_CYC,
                       train=C.TRAIN_GROUPS, test=C.TEST_GROUPS)
    path = os.path.join(C.DATA, "fit_models.json")
    with open(path, "w") as fh:
        json.dump(out, fh, indent=2)
    print("wrote", path)


if __name__ == "__main__":
    main()
