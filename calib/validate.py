"""Held-out evaluation of all converters and the ablations.

Writes:
  data/results_table.csv   per held-out group and combined: Emax, MAE, RMSE
  data/error_vs_temp.csv   per-point signed error, for the error plots
  data/supply_sensitivity.csv
Error e = T_est - T_actual. Only held-out groups are reported.
"""
import json
import os
import numpy as np
import pandas as pd
import common as C
import fit
import baselines as B
import fixed_point as FP


def metrics(e):
    return dict(Emax=float(np.max(np.abs(e))), MAE=float(np.mean(np.abs(e))),
                RMSE=float(np.sqrt(np.mean(e ** 2))), N=int(len(e)))


def main():
    df = C.load_sweep()
    train, test = C.split(df)
    test = test.reset_index(drop=True)
    models = json.load(open(os.path.join(C.DATA, "fit_models.json")))

    preds = {}
    for name in ["proposed", "no_P", "interact", "linear_R"]:
        preds[name] = fit.predict(models[name], test)
    for name, fn in B.BASELINES.items():
        preds[name] = fn(train, test)

    # Quantized proposed model through the bit-exact integer path (RTL arithmetic).
    nr_nom = models["meta"]["NR_NOM"]
    q = [FP.to_q16(v) for v in models["proposed"]["beta"]]
    # the proposed model is [a0, a1, a2, b]; order matches fit.FEATURES["proposed"]
    tq = np.array([FP.q10_6_to_c(FP.temp_q10_6(int(ns), int(nr), q, nr_nom))
                   for ns, nr in zip(test.NS, test.NR)])
    preds["proposed_Q16_rtl"] = tq

    rows = []
    groups = {f"{c}_{v:.2f}V": (test.corner == c) & np.isclose(test.vdd_V, v)
              for c, v in C.TEST_GROUPS}
    for name, p in preds.items():
        e = p - test.temp_C.values
        for gname, m in groups.items():
            rows.append(dict(method=name, group=gname, **metrics(e[m.values])))
        rows.append(dict(method=name, group="combined", **metrics(e)))
    res = pd.DataFrame(rows)
    res.to_csv(os.path.join(C.DATA, "results_table.csv"), index=False)

    ev = test[["corner", "vdd_V", "temp_C"]].copy()
    for name, p in preds.items():
        ev[name] = p - test.temp_C.values
    ev.to_csv(os.path.join(C.DATA, "error_vs_temp.csv"), index=False)

    # Supply sensitivity: TT at 1.62 V (training) and 1.98 V (held-out), same temperatures.
    lo = df[(df.corner == "tt") & np.isclose(df.vdd_V, 1.62)].set_index("temp_C")
    hi = df[(df.corner == "tt") & np.isclose(df.vdd_V, 1.98)].set_index("temp_C")
    common_t = lo.index.intersection(hi.index)
    dV_mV = (1.98 - 1.62) * 1000
    sv_rows = []
    for name, fn in [("proposed", lambda d: fit.predict(models["proposed"], d)),
                     ("no_P", lambda d: fit.predict(models["no_P"], d)),
                     ("single_RO_uncal", lambda d: B.eval_single(train, d)),
                     ("dual_RO_uncal", lambda d: B.eval_dual_uncal(train, d))]:
        t_lo = fn(lo.loc[common_t].reset_index())
        t_hi = fn(hi.loc[common_t].reset_index())
        sv = np.mean(np.abs(t_hi - t_lo)) / dV_mV   # C per mV
        sv_rows.append(dict(method=name, SV_C_per_mV=float(sv), dV_mV=dV_mV))
    pd.DataFrame(sv_rows).to_csv(os.path.join(C.DATA, "supply_sensitivity.csv"), index=False)

    pd.set_option("display.width", 200)
    print(res.pivot_table(index="method", columns="group", values="RMSE").round(3))
    print(res[res.group == "combined"][["method", "Emax", "MAE", "RMSE"]].round(3).to_string(index=False))
    print(pd.DataFrame(sv_rows).round(5).to_string(index=False))


if __name__ == "__main__":
    main()
