# PVT-robust dual-RO temperature sensor with digital calibration (SKY130, simulation only)

**Status: partial. Simulation-only. No silicon data is used or claimed.**

## Question

Does the reference-derived process proxy P improve held-out accuracy over a second-order ratio-only calibration?

**Answer on this dataset: no.** Judged only on held-out corners and supply, the P term does not reduce error (combined RMSE 34.2 C with P vs 29.6 C without P). Per group, P helps at SF (22.6 vs 27.6 C) and hurts at FS (37.5 vs 33.3 C) and TT 1.98 V (39.9 vs 27.6 C). The rule was to keep P only if held-out error improves, so P is not kept. Neither calibrated model is usable: both are worse than the one-point and two-point dual-RO baselines.

## Main finding

The ratio R = fS/fR does have a strong temperature slope at every corner (dR/dT = 1.1 to 1.8 x 10^-3 per C, so the critical gate passes). But process changes the sensing-RO slope too. The two observables (R, P) therefore cannot identify temperature across these corners. For example, TT at 65 C and FS at 110 C land within 0.007 of each other in normalized (R, P) space (45 C apart). A quadratic, cubic, or cross-term polynomial in (R, P) fits all five corners in-sample only to about 19 C RMSE, so this is a sensing-information limit, not a fitting-order problem.

## Held-out results (combined over TT 1.98 V, FS 1.8 V, SF 1.8 V)

| Method | Emax (C) | MAE (C) | RMSE (C) |
|---|---|---|---|
| (1) uncalibrated single RO | 49.2 | 22.0 | 28.6 |
| (2) uncalibrated dual RO | 48.5 | 23.1 | 26.0 |
| (3) one-point dual RO | 29.8 | 9.2 | 11.2 |
| (4) two-point dual RO | 11.6 | 2.3 | 3.8 |
| proposed (2nd-order + P) | 61.7 | 31.6 | 34.2 |
| ablation: 2nd-order, no P | 66.0 | 24.8 | 29.6 |
| ablation: + R*P | 61.4 | 36.3 | 37.9 |
| ablation: linear in R | 65.3 | 24.4 | 29.1 |

Per-group tables (per corner and supply, for Emax, MAE and RMSE) are in `docs/results_tables.md`. Every value comes from `calib/validate.py`. The two-point baseline uses that chip's own -40 C and 125 C readings. The one-point baseline uses its 25 C reading. Both are allowed by the spec, but they are not fair to the calibrated polynomial, which uses no per-chip readings.

## Supply sensitivity (TT, 1.62 V vs 1.98 V)

| Method | SV (C/mV) |
|---|---|
| proposed | 0.171 |
| no P | 0.058 |
| dual RO uncalibrated | 0.096 |
| single RO uncalibrated | 0.018 |

These values reflect calibration error at the two supplies, not the raw supply sensitivity of the ratio. The benchmark in the spec is Anand et al. 2016 at 0.034 C/mV, measured in silicon at 65 nm. These numbers are not comparable to it.

## Verification

- 10 of 10 unit testbenches pass (`make rtl-unit`, `logs/rtl_unit.log`).
- Top-level co-simulation: 68 of 68 conversions match the bit-exact Python model with zero mismatches (`make cosim`, `logs/cosim.log`). The RTL uses the proposed Q16.16 coefficients. Its error against true temperature matches the float model (RMSE 29.5 C).
- Captured counts are about 2.5 x 10^-4 above the ideal window count for both rings. That is one extra clock cycle in a 4096-cycle window: the FSM takes one cycle to leave MEASURE after the window timer fires. R is unaffected because both rings see the same window. P uses the ideal nominal count, so the nominal count should use the effective window (WINDOW + 1 cycles) in a later revision.

## Gate status

| Step | Status | Evidence |
|---|---|---|
| 1. Toolchain | Pass, with deviation | iverilog 12.0, ngspice-42, yosys 0.33 (`versions.md`). PDK from GitHub, not volare. |
| 2. Oscillators designed and simulated | Pass | Stable oscillation for both rings at N=5 and N=7 (`calib/data/sweep_raw.csv`). |
| 3. PVT characterization | Pass on slope, fails on identifiability | 680 points at 5 C steps. 5 corners, 3 supplies (TT), 2 ring lengths (TT). |
| 4. Python calibration on held-out data | Run, result negative | `calib/validate.py`, `docs/results_tables.md`. The proposed model does not meet the 2-point baseline. |
| 5. RTL implementation | Pass | 12 modules in `rtl/`, 10 unit benches pass. |
| 6. Analog-digital integration | Pass in simulation | `tb/tb_sensor_top.v`, bit-exact co-simulation. |
| 7. Synthesis + STA | Not done | Generic Yosys only: about 30,000 cells, dominated by the combinational 44-bit divider and 64-bit multipliers. No sky130 mapping, no OpenSTA. |
| 8. Layout (Magic, DRC, LVS) | Not done | Magic and Netgen not installed. |
| 9. Post-layout extraction and re-simulation | Not done | Depends on 8. |
| 10. Final tables and figures | Partial | Tables and figures are generated from runs. Monte Carlo, layout screenshot, and block/flow diagrams are missing. |

## Deviations from the spec

- **PDK**: the SKY130 model library was cloned from GitHub at a pinned commit, not installed through volare (storage bucket unreachable).
- **Models**: the device models are used as provided. Spectre-style include lines were patched for ngspice. Mismatch files were not used.
- **Monte Carlo**: not run. The spec allows an external perturbation harness labeled "exploratory, not foundry-qualified". Not built yet.
- **Nominal point**: TT, 25 C, 1.8 V. The grid has no 27 C point.
- **Ports**: clock and reset are added to the sequential modules. Ring clocks (ro_s_clk, ro_r_clk) and the coefficient bus (cfg_*) are extra ports on `sensor_top`, so the integration boundary is visible.
- **Fixed-point range**: R is UQ4.20, but R^2 is truncated to 24 bits. This is safe for R below about 2. The ratio range here is 0.1 to 0.5.
- **Window**: 65536-cycle window in the chip model (655 us at 100 MHz). The testbench uses 4096 cycles to keep simulation time reasonable.
- **Sweep speed**: the sandbox gives effectively one core of ngspice throughput, so the sweep ran serially (about 50 minutes). Six SS/SF cold points needed a 300 ns window, applied by `ngspice/rerun_failed.py`.

## Recommended next steps

1. Decide whether P should stay. On this evidence it should not, and the RTL should be reduced to the no-P datapath if the design is kept.
2. Redesign the process observable: the reference RO needs a larger process sensitivity relative to its temperature coefficient, so process can be separated from temperature. This is a design change, not a calibration change.
3. Add Monte Carlo (mismatch-based) process samples to the training set. Five corners give too few process points to fit any process term.
4. Replace the combinational divider in `ratio_calculator` with a sequential one, and check the calibration multipliers. The current datapath is too large for this design.
5. Then continue to synthesis with the SKY130 liberty, STA, layout, and extraction.
