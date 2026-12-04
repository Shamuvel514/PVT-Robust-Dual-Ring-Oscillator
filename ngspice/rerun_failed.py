#!/usr/bin/env python3
"""Re-simulate sweep points that failed with the default transient window.

The slowest cold corners (SS/SF, -40..-30 C) need more than 90 ns for six
sensing-ring periods, so they are re-run here with a 300 ns window. Results
replace the failed rows in place, and the error column is cleared.
"""
import os
import sys
import pandas as pd
import gen_netlist as G
import run_sweep as S

CSV = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "calib", "data", "sweep_raw.csv")


def main():
    # The window is passed through the environment so the simulate() subprocess sees it.
    os.environ["ROS_TSTOP"] = "300n"
    df = pd.read_csv(CSV)
    bad = df[df.error.notna()].index
    for i in bad:
        r = df.loc[i]
        job = (r.kind, int(r.N), r.corner, float(r.temp_C), float(r.vdd_V))
        out = S.simulate(job)
        print(job, "->", "ok" if out[-1] == "" else out[-1], flush=True)
        if out[-1] == "":
            df["error"] = df["error"].astype(object)
            df.loc[i, "freq_Hz"] = float(out[5])
            df.loc[i, "idd_avg_A"] = float(out[6])
            df.loc[i, "power_W"] = float(out[7])
            df.loc[i, "error"] = None
    df.to_csv(CSV, index=False, float_format="%.6e")
    print("remaining failures:", int(df.error.notna().sum()))


if __name__ == "__main__":
    sys.exit(main())
