#!/usr/bin/env python3
"""Generate ngspice netlists for the dual ring-oscillator sensor.

ROS  (sensing RO)   : N-stage current-starved ring. Each inverter has a PMOS
                      starver (gate VBP) on top and an NMOS starver (gate VBN)
                      on the bottom. Bias voltages are ideal sources.
ROR  (reference RO) : N-stage plain CMOS inverter ring, weaker sizing.

Device ports follow the SKY130 subcircuit order: d g s b.
Every netlist measures the oscillation period over 10 cycles (between the
4th and 10th rising crossings of VDD/2 on node n1, i.e. 6 cycles) and the average supply
current over the same window.

Usage: gen_netlist.py <kind ros|ror> <N> <corner> <temp_C> <vdd_V> <out.cir> [--flat <deck>]
"""
import argparse
import os

# Starting sizes from the project spec (um). Final values come from the sweep.
SIZING = {
    "ros": dict(WN=0.42, WP=0.84, WSN=0.84, WSP=1.68, VBN=0.90, VBP=0.90),
    "ror": dict(WN=0.42, WP=0.84, WSN=None, WSP=None, VBN=None, VBP=None),
}
L_UM = 0.15
# Transient windows. The sensing ring is slow at cold/low-VDD (period up to
# ~4 ns with N=5, ~6 ns with N=7), so it needs ~150 ns to reach the 15th rising
# edge. The reference ring is ~20x faster and uses a short window.
TSTEP_TSTOP = {"ros": ("10p", "90n"), "ror": ("5p", "10n")}
# Period is measured over 6 cycles (rising edges 4 to 10) after start-up.


def build(kind, n, corner, temp, vdd, deck, sizing=None):
    if n % 2 == 0:
        raise ValueError("ring length must be odd")
    s = dict(SIZING[kind])
    if sizing:
        s.update(sizing)
    lines = [
        f"* {kind.upper()} {n}-stage ring, corner={corner}, T={temp}C, VDD={vdd}V",
        f".include {os.path.abspath(deck)}",
        f".temp {temp}",
        f"VDD vdd 0 {vdd}",
        f".param L={L_UM}",
    ]
    if kind == "ros":
        lines.append(f"VBN vbn 0 {s['VBN']}")
        # VBP given as the PMOS starver gate-source overdrive from VDD.
        lines.append(f"VBP vbp 0 {vdd - s['VBP']}")
    for i in range(1, n + 1):
        a = f"n{i}"
        b = f"n{i % n + 1}"           # inverter output feeds next input
        if kind == "ros":
            # PMOS starver: vdd -> mp_top, gate vbp; inverter PMOS: mp_top -> out
            lines.append(f"XPS{i} pt{i} vbp vdd vdd sky130_fd_pr__pfet_01v8 L={{L}} W={s['WSP']} nf=1 m=1")
            lines.append(f"XPI{i} {b} {a} pt{i} pt{i} sky130_fd_pr__pfet_01v8 L={{L}} W={s['WP']} nf=1 m=1")
            lines.append(f"XNI{i} {b} {a} nt{i} 0 sky130_fd_pr__nfet_01v8 L={{L}} W={s['WN']} nf=1 m=1")
            lines.append(f"XNS{i} nt{i} vbn 0 0 sky130_fd_pr__nfet_01v8 L={{L}} W={s['WSN']} nf=1 m=1")
        else:
            lines.append(f"XPI{i} {b} {a} vdd vdd sky130_fd_pr__pfet_01v8 L={{L}} W={s['WP']} nf=1 m=1")
            lines.append(f"XNI{i} {b} {a} 0 0 sky130_fd_pr__nfet_01v8 L={{L}} W={s['WN']} nf=1 m=1")
    # kick: alternate node levels so the odd ring has one inconsistency
    ic = " ".join(f"v(n{i})={0 if i % 2 else vdd}" for i in range(1, n + 1))
    lines.append(f".ic {ic}")
    tstep, tstop = TSTEP_TSTOP[kind]
    # Optional override used only for re-running points that exceeded the window.
    if kind == "ros" and os.environ.get("ROS_TSTOP"):
        tstop = os.environ["ROS_TSTOP"]
    lines.append(f".tran {tstep} {tstop} uic")
    lines += [
        ".control",
        "run",
        "meas tran ta when v(n1)={0.5*%s} rise=4" % vdd,
        "meas tran tb when v(n1)={0.5*%s} rise=10" % vdd,
        "meas tran qa avg i(VDD) from=ta to=tb",
        "let period = (tb-ta)/6",
        "let freq = 1/period",
        "print freq",
        "print qa",
        ".endc",
        ".end",
    ]
    return "\n".join(lines) + "\n"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("kind", choices=["ros", "ror"])
    ap.add_argument("n", type=int)
    ap.add_argument("corner")
    ap.add_argument("temp", type=float)
    ap.add_argument("vdd", type=float)
    ap.add_argument("out")
    ap.add_argument("--flat", required=True, help="flattened corner deck")
    a = ap.parse_args()
    with open(a.out, "w") as fh:
        fh.write(build(a.kind, a.n, a.corner, a.temp, a.vdd, a.flat))


if __name__ == "__main__":
    main()
