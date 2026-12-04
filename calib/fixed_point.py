"""Bit-exact integer model of the RTL conversion path.

Mirrors rtl/ratio_calculator.v, rtl/process_index.v and rtl/calibration_unit.v.
Every operation uses the same widths, truncation and rounding as the Verilog:
  R      = ((NS << 20) // NR) & 0xFFFFFF           UQ4.20, 24 bit (0 if NR == 0)
  R^2    = ((R * R) >> 20) & 0xFFFFFF              (R^2 wraps above R ~ 2 by design)
  P_u    = clamp(floor(dN * K / 2^20) + 32768, 0, 65535), dN = NR - NR_NOM,
           K = floor(2^34 / NR_NOM)
  T_Q16  = a0 + ((a1*R + 2^19) >> 20) + ((a2*R2 + 2^19) >> 20) + ((b*P_s + 2^13) >> 14)
  T_Q10  = clamp((T_Q16 + 2^9) >> 10, -32768, 32767)
Python's >> on negative ints is an arithmetic (floor) shift, as in Verilog >>>.
"""

MASK24 = (1 << 24) - 1


def to_q16(x):
    """Round a real coefficient to Q16.16 signed 32-bit, saturating."""
    v = int(round(x * 65536))
    return max(-(1 << 31), min((1 << 31) - 1, v))


def ratio_uq420(ns, nr):
    if nr == 0:
        return 0
    return ((ns << 20) // nr) & MASK24


def process_u16(nr, nr_nom):
    k = (1 << 34) // nr_nom
    dn = nr - nr_nom
    p = (dn * k) >> 20
    pu = p + 32768
    return max(0, min(65535, pu))


def temp_q10_6(ns, nr, coeffs_q16, nr_nom):
    """coeffs_q16 = (a0, a1, a2, b) as Q16.16 integers."""
    a0, a1, a2, b = coeffs_q16
    r = ratio_uq420(ns, nr)
    r2 = ((r * r) >> 20) & MASK24
    p_s = process_u16(nr, nr_nom) - 32768
    t = a0 + ((a1 * r + (1 << 19)) >> 20) + ((a2 * r2 + (1 << 19)) >> 20) \
        + ((b * p_s + (1 << 13)) >> 14)
    q = (t + (1 << 9)) >> 10
    return max(-32768, min(32767, q))


def q10_6_to_c(q):
    return q / 64.0
