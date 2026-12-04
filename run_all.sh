#!/usr/bin/env bash
# End-to-end reproduction after the SKY130 model tree is in place.
# Usage: ./run_all.sh [--skip-sweep]
set -euo pipefail
cd "$(dirname "$0")"
SKIP=${1:-}
make setup
[ "$SKIP" = "--skip-sweep" ] || make sweep
make fit
make validate
make figures
make rtl
