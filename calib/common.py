"""Shared data handling for the dual-RO sensor calibration.

Definitions (used everywhere, keep in sync with rtl/):
  F_CLK        system clock used for the counting window (100 MHz)
  WINDOW_CYC   measurement window in clk cycles (chip value, 65536 -> 655.36 us)
  NS, NR       RO edge counts over the window: floor(f * WINDOW_CYC / F_CLK)
  R            count ratio  = NS / NR  (identical to fS / fR over one window)
  NR_NOM       reference count at the nominal point (TT, 25 C, 1.8 V)
  P            process proxy = (NR - NR_NOM) / NR_NOM
  Training set : corners TT (1.62, 1.8 V), FF, SS (1.8 V)
  Held-out set : TT at 1.98 V, FS and SF at 1.8 V  (never used to fit)
"""
import os
import numpy as np
import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "data")
SWEEP = os.path.join(DATA, "sweep_raw.csv")

F_CLK = 100e6
WINDOW_CYC = 65536
NOM_CORNER, NOM_VDD, NOM_TEMP = "tt", 1.8, 25
TRAIN_GROUPS = [("tt", 1.62), ("tt", 1.8), ("ff", 1.8), ("ss", 1.8)]
TEST_GROUPS = [("tt", 1.98), ("fs", 1.8), ("sf", 1.8)]


def load_sweep(path=SWEEP, n_ring=5):
    """Return one row per (corner, vdd, temp) with fS, fR and currents."""
    raw = pd.read_csv(path)
    if raw["error"].notna().any():
        bad = raw[raw["error"].notna()]
        raise ValueError(f"{len(bad)} sweep points failed; rerun or fix them first")
    s = raw[(raw.kind == "ros") & (raw.N == n_ring)]
    r = raw[(raw.kind == "ror") & (raw.N == n_ring)]
    key = ["corner", "temp_C", "vdd_V"]
    m = s.merge(r, on=key, suffixes=("_s", "_r"), validate="one_to_one")
    df = pd.DataFrame({
        "corner": m["corner"], "temp_C": m["temp_C"], "vdd_V": m["vdd_V"],
        "fS": m["freq_Hz_s"], "fR": m["freq_Hz_r"],
        "idd_S": m["idd_avg_A_s"], "idd_R": m["idd_avg_A_r"],
        "power_S": m["power_W_s"], "power_R": m["power_W_r"],
    })
    df["NS"] = np.floor(df.fS * WINDOW_CYC / F_CLK).astype(np.int64)
    df["NR"] = np.floor(df.fR * WINDOW_CYC / F_CLK).astype(np.int64)
    df["R"] = df.NS / df.NR
    nom = df[(df.corner == NOM_CORNER) & (df.vdd_V == NOM_VDD) & (df.temp_C == NOM_TEMP)]
    assert len(nom) == 1, "nominal point missing"
    df["NR_NOM"] = int(nom.NR.iloc[0])
    df["P"] = (df.NR - df.NR_NOM) / df.NR_NOM
    return df


def group_mask(df, groups):
    m = np.zeros(len(df), dtype=bool)
    for c, v in groups:
        m |= (df.corner.values == c) & np.isclose(df.vdd_V.values, v)
    return m


def split(df):
    tr = group_mask(df, TRAIN_GROUPS)
    te = group_mask(df, TEST_GROUPS)
    return df[tr].reset_index(drop=True), df[te].reset_index(drop=True)
