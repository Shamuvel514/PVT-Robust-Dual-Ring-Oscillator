#!/usr/bin/env python3
"""RTL <-> Python co-simulation driver.

  prepare : writes tb/generated/{stimulus.txt,params.vh,coeffs.vh} from the
            sweep and the fitted proposed model (Q16.16 coefficients).
  check   : reads sim/rtl_results.txt and compares every RTL conversion with the
            bit-exact integer model on the same captured counts. Reports
            mismatches (must be zero) and the RTL-vs-true quantization error.
"""
import argparse
import json
import os
import numpy as np
import common as C
import fixed_point as FP

ROOT = os.path.abspath(os.path.join(C.HERE, ".."))
GEN = os.path.join(ROOT, "tb", "generated")
SIM = os.path.join(ROOT, "sim")
TB_WINDOW = 4096


def nr_nom_tb(df):
    return int(np.floor(df[(df.corner == C.NOM_CORNER) & np.isclose(df.vdd_V, C.NOM_VDD)
                            & (df.temp_C == C.NOM_TEMP)].fR.iloc[0] * TB_WINDOW / C.F_CLK))


def prepare():
    os.makedirs(GEN, exist_ok=True)
    df = C.load_sweep()
    models = json.load(open(os.path.join(C.DATA, "fit_models.json")))
    beta = models["proposed"]["beta"]                  # [a0, a1, a2, b]
    q = [FP.to_q16(v) for v in beta]
    nn = nr_nom_tb(df)
    # Stimulus: TT at 1.8 V (all temperatures) and TT at 1.98 V (held-out supply).
    sel = df[(df.corner == "tt") & (np.isclose(df.vdd_V, 1.8) | np.isclose(df.vdd_V, 1.98))]
    with open(os.path.join(GEN, "stimulus.txt"), "w") as fh:
        for _, r in sel.iterrows():
            fh.write(f"{r.fS:.6e} {r.fR:.6e} {r.temp_C}\n")
    with open(os.path.join(GEN, "params.vh"), "w") as fh:
        fh.write(f"localparam [23:0] NR_NOM_TB = {nn};  // TT 25C 1.8V count over {TB_WINDOW} cycles\n")
    names = ["A0", "A1", "A2", "B"]
    with open(os.path.join(GEN, "coeffs.vh"), "w") as fh:
        for n, v in zip(names, q):
            fh.write(f"localparam [31:0] {n} = 32'h{v & 0xFFFFFFFF:08X};  // {v}\n")
    print(f"stimulus points={len(sel)} NR_NOM_TB={nn} coeffs(Q16.16)={q}")


def check():
    path = os.path.join(SIM, "rtl_results.txt")
    df = C.load_sweep()
    nn = nr_nom_tb(df)
    models = json.load(open(os.path.join(C.DATA, "fit_models.json")))
    q = [FP.to_q16(v) for v in models["proposed"]["beta"]]
    rows = np.loadtxt(path, ndmin=2)
    mism = 0
    errs_rtl = []
    errs_float = []
    for fS, fR, ns, nr, t_rtl, ok in rows:
        ns, nr, t_rtl = int(ns), int(nr), int(t_rtl)
        t_model = FP.temp_q10_6(ns, nr, q, nn)
        if t_model != t_rtl:
            mism += 1
            print(f"MISMATCH fS={fS:.4e} NS={ns} NR={nr} rtl={t_rtl} model={t_model}")
        # true temperature from the sweep row with the same fS/fR
        m = df[np.isclose(df.fS, fS, rtol=1e-6) & np.isclose(df.fR, fR, rtol=1e-6)]
        if len(m):
            t_true = float(m.temp_C.iloc[0])
            errs_rtl.append(FP.q10_6_to_c(t_rtl) - t_true)
    errs_rtl = np.array(errs_rtl)
    print(f"conversions={len(rows)} mismatches={mism}")
    if len(errs_rtl):
        print(f"RTL error vs true T (C): max|e|={np.max(np.abs(errs_rtl)):.4f} "
              f"MAE={np.mean(np.abs(errs_rtl)):.4f} RMSE={np.sqrt(np.mean(errs_rtl**2)):.4f}")
    return mism


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["prepare", "check"])
    a = ap.parse_args()
    if a.mode == "prepare":
        prepare()
    else:
        raise SystemExit(check())
