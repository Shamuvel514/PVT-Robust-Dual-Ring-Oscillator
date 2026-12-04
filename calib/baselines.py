"""Baseline converters, all evaluated on held-out data only.

(1) uncalibrated single RO : T from fS alone, 2nd-order curve fitted on the
                             nominal corner (TT, 1.8 V). No per-chip information.
(2) uncalibrated dual RO   : same curve on R, nominal corner only.
(3) one-point dual RO      : (2) plus a per-chip offset from one reading at 25 C.
(4) two-point dual RO      : (2) plus a per-chip gain and offset from readings at
                             -40 C and 125 C.
"""
import numpy as np
import common as C


def nominal_curve(train, x_col):
    nom = train[(train.corner == C.NOM_CORNER) & np.isclose(train.vdd_V, C.NOM_VDD)]
    x = nom[x_col].values
    y = nom.temp_C.values.astype(float)
    return np.polyfit(x, y, 2)


def eval_single(train, test):
    c = nominal_curve(train, "fS")
    return np.polyval(c, test.fS.values)


def eval_dual_uncal(train, test):
    c = nominal_curve(train, "R")
    return np.polyval(c, test.R.values)


def eval_one_point(train, test):
    c = nominal_curve(train, "R")
    out = np.empty(len(test))
    for (corner, vdd), g in test.groupby(["corner", "vdd_V"]):
        idx = g.index.values
        ref = g[g.temp_C == 25]
        assert len(ref) == 1
        off = 25 - np.polyval(c, ref.R.values[0])
        out[idx] = np.polyval(c, g.R.values) + off
    return out


def eval_two_point(train, test):
    c = nominal_curve(train, "R")
    out = np.empty(len(test))
    for (corner, vdd), g in test.groupby(["corner", "vdd_V"]):
        idx = g.index.values
        lo = g[g.temp_C == -40].iloc[0]
        hi = g[g.temp_C == 125].iloc[0]
        g_lo = np.polyval(c, lo.R)
        g_hi = np.polyval(c, hi.R)
        gain = (125 - (-40)) / (g_hi - g_lo)
        out[idx] = (np.polyval(c, g.R.values) - g_lo) * gain + (-40)
    return out


BASELINES = {
    "single_RO_uncal": eval_single,
    "dual_RO_uncal": eval_dual_uncal,
    "dual_RO_1pt": eval_one_point,
    "dual_RO_2pt": eval_two_point,
}
