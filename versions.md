# Pinned tool and PDK versions

These are the versions this repository was run with. Simulation numbers depend on them.

| Component | Version / pin | Notes |
|---|---|---|
| Icarus Verilog | 12.0 (stable) | `iverilog -V` |
| ngspice | 42 (`ngspice-42`) | `ngspice -v` |
| Yosys | 0.33 (git sha1 2584903a060) | generic synthesis only so far |
| OpenSTA | not run | timing step not done |
| Magic / Netgen / KLayout | not installed | layout step not done |
| Python | 3.13.18 | `python3 --version` |
| numpy | 2.5.3 | |
| pandas | 3.0.5 | |
| matplotlib | 3.11.2 | |
| scikit-learn | 1.9.1 | installed; the fit uses numpy least squares |
| SKY130 device models | `google/skywater-pdk-libs-sky130_fd_pr` @ `f62031a1be9aefe902d6d54cddd6f59b57627436` | **Deviation:** the spec asks for a volare-pinned release. volare downloads from a storage bucket that the build sandbox could not reach, so the model library was cloned from GitHub at this commit. The SKY130 standard-cell library is not used yet. |

## Model-tree setup

1. `git clone` the library above (`make pdk` does this).
2. `ngspice/patch_pdk_for_ngspice.sh` rewrites Spectre-style `include "x"` lines and `.pm3` references so ngspice can read them.
3. `ngspice/flatten_models.py` inlines the requested corner section (`tt`, `ff`, `ss`, `fs`, `sf`) into one deck.

## Corners and models

- Corners: TT, FF, SS, FS, SF from the library's `sky130.lib.spice` sections.
- Monte Carlo mismatch files are not included in the decks. Monte Carlo is not run (see the report).
