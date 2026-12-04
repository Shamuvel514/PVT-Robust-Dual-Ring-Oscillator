#!/usr/bin/env bash
# Make the SkyWater sky130 device-model tree loadable by ngspice-42.
# The upstream files use Spectre-style `include "x"` lines (no leading dot),
# which ngspice rejects. This rewrites them to SPICE `.include "x"`.
# Idempotent. Usage: patch_pdk_for_ngspice.sh <path-to-skywater-pdk-libs-sky130_fd_pr>
set -euo pipefail
ROOT="${1:?usage: $0 <sky130 libs root>}"
find "$ROOT/cells" "$ROOT/models" -name "*.spice" -type f -print0 \
  | xargs -0 sed -i -E 's/^include "/.include "/'
# Some files reference X.pm3 while the shipped file is X.pm3.spice.
find "$ROOT/cells" "$ROOT/models" -name "*.spice" -type f -print0 \
  | xargs -0 sed -i -E 's/(\.include "[^"]*\.pm3)"/\1.spice"/'
echo "patched Spectre-style include lines under $ROOT"
