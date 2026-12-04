"""Figures for the report. Every figure has its data CSV in calib/data/."""
import os
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import common as C

FIG = os.path.abspath(os.path.join(C.HERE, "..", "docs", "figures"))


def main():
    os.makedirs(FIG, exist_ok=True)
    df = C.load_sweep()
    # fS(T), fR(T), R(T) per corner at 1.8 V
    sub = df[np.isclose(df.vdd_V, 1.8)].sort_values(["corner", "temp_C"])
    sub[["corner", "temp_C", "vdd_V", "fS", "fR", "R", "P"]].to_csv(
        os.path.join(C.DATA, "fig_freq_ratio_vs_T.csv"), index=False)
    fig, ax = plt.subplots(1, 3, figsize=(13, 3.8))
    for c, g in sub.groupby("corner"):
        ax[0].plot(g.temp_C, g.fS / 1e6, label=c)
        ax[1].plot(g.temp_C, g.fR / 1e6, label=c)
        ax[2].plot(g.temp_C, g.R, label=c)
    for a, t in zip(ax, ["sensing RO fS (MHz)", "reference RO fR (MHz)", "ratio R = fS/fR"]):
        a.set_xlabel("temperature (C)"); a.set_title(t); a.grid(alpha=.3); a.legend(title="corner")
    fig.tight_layout(); fig.savefig(os.path.join(FIG, "fig_freq_ratio_vs_T.png"), dpi=150)

    # error vs temperature per model (held-out groups)
    ev = pd.read_csv(os.path.join(C.DATA, "error_vs_temp.csv"))
    models = ["proposed", "no_P", "single_RO_uncal", "dual_RO_uncal", "dual_RO_1pt", "dual_RO_2pt"]
    fig, axes = plt.subplots(1, 3, figsize=(13, 3.8), sharey=True)
    for a, (c, v) in zip(axes, C.TEST_GROUPS):
        g = ev[(ev.corner == c) & np.isclose(ev.vdd_V, v)].sort_values("temp_C")
        for m in models:
            a.plot(g.temp_C, g[m], label=m)
        a.axhline(0, color="k", lw=.6); a.set_title(f"held-out {c.upper()} {v:.2f} V")
        a.set_xlabel("temperature (C)"); a.grid(alpha=.3)
    axes[0].set_ylabel("error T_est - T (C)"); axes[-1].legend(fontsize=7)
    fig.tight_layout(); fig.savefig(os.path.join(FIG, "fig_error_vs_T_heldout.png"), dpi=150)
    print("figures written to", FIG)


if __name__ == "__main__":
    main()
