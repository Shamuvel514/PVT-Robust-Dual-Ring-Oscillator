#!/usr/bin/env python3
"""Run the PVT characterization sweep for the dual-RO sensor.

Writes one CSV row per simulated point:
  kind, N, corner, temp_C, vdd_V, freq_Hz, idd_avg_A, power_W
Simulations run serially by default: the sandbox gives effectively one
core of ngspice throughput, so extra workers did not help. A point that fails to oscillate is
recorded with empty values and an error column so it can be inspected.

Usage: run_sweep.py <out_csv> [--jobs 2] [--plan full|quick]
"""
import argparse
import csv
import os
import re
import subprocess
import tempfile
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
NGSPICE_MODELS = "/home/claude/work/skywater-pdk-libs-sky130_fd_pr/models"
TEMPS = list(range(-40, 130, 5))  # -40..125 C, 5 C steps


def plan(kind_name):
    rows = []
    # A: TT corner, all supplies, both ring lengths, both oscillators
    for kind in ("ros", "ror"):
        for n in (5, 7):
            for vdd in (1.62, 1.8, 1.98):
                for t in TEMPS:
                    rows.append((kind, n, "tt", t, vdd))
    # B: skew corners at nominal supply, 5-stage only (proposed design)
    for corner in ("ff", "ss", "fs", "sf"):
        for kind in ("ros", "ror"):
            for t in TEMPS:
                rows.append((kind, 5, corner, t, 1.8))
    if kind_name == "quick":
        rows = [r for r in rows if r[1] == 5 and r[2] == "tt" and r[4] == 1.8]
    return rows


def simulate(job):
    kind, n, corner, t, vdd = job
    deck = os.path.join(HERE, "decks", "flat", f"sky130_{corner}.lib")
    with tempfile.TemporaryDirectory(dir=os.path.join(HERE, "decks")) as td:
        cir = os.path.join(td, "run.cir")
        subprocess.run(
            ["python3", os.path.join(HERE, "gen_netlist.py"), kind, str(n), corner,
             str(t), str(vdd), cir, "--flat", deck], check=True)
        res = subprocess.run(["ngspice", "-b", cir], cwd=NGSPICE_MODELS,
                             capture_output=True, text=True, timeout=600)
    out = res.stdout + res.stderr
    f = re.search(r"^freq\s*=\s*([-+0-9.eE]+)", out, re.M)
    q = re.search(r"^qa\s*=\s*([-+0-9.eE]+)", out, re.M)
    if not f or not q:
        err = "no_oscillation_or_meas_fail"
        return (kind, n, corner, t, vdd, "", "", "", err)
    freq = float(f.group(1))
    qa = float(q.group(1))
    # `meas ... avg i(VDD)` already returns the mean current over the window
    idd = abs(qa)
    return (kind, n, corner, t, vdd, f"{freq:.6e}", f"{idd:.6e}",
            f"{idd * vdd:.6e}", "")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--jobs", type=int, default=1)
    ap.add_argument("--plan", default="full", choices=["full", "quick"])
    a = ap.parse_args()
    jobs = plan(a.plan)
    print(f"{len(jobs)} points", flush=True)
    with open(a.out, "w", newline="") as fh, ProcessPoolExecutor(a.jobs) as ex:
        w = csv.writer(fh)
        w.writerow(["kind", "N", "corner", "temp_C", "vdd_V", "freq_Hz",
                    "idd_avg_A", "power_W", "error"])
        for i, row in enumerate(ex.map(simulate, jobs, chunksize=4), 1):
            w.writerow(row)
            fh.flush()
            if i % 40 == 0:
                print(f"{i}/{len(jobs)}", flush=True)
    print("done", flush=True)


if __name__ == "__main__":
    main()
