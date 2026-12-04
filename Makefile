# Dual-RO temperature sensor, SKY130. Run `make help` for targets.
# Simulation-only results. No silicon data is used or claimed anywhere.
PY      ?= python3
SKY_LIBS ?= $(HOME)/work/skywater-pdk-libs-sky130_fd_pr
IVERILOG ?= iverilog
VVP      ?= vvp
RTL      := $(wildcard rtl/*.v)
TBS      := $(wildcard tb/tb_*.v)
SCRATCH  := sim/unit

.PHONY: help setup pdk sweep fit validate figures rtl-unit rtl-top rtl cosim all clean

help:
	@echo "setup      check tools and Python packages"
	@echo "pdk        clone + patch + flatten the SKY130 model deck (needs git, network)"
	@echo "sweep      full PVT characterization (~45-60 min on 1 core)"
	@echo "fit        fit calibration models on training corners"
	@echo "validate   held-out evaluation tables"
	@echo "figures    plots (from CSVs)"
	@echo "rtl-unit   all unit testbenches"
	@echo "rtl-top    top-level co-simulation (fixed-point stimulus)"
	@echo "cosim      prepare stimulus, run rtl-top, check bit-exact"
	@echo "all        everything after pdk"

setup:
	$(PY) -c "import numpy, pandas, matplotlib, sklearn; print('python deps ok')"
	$(IVERILOG) -V | head -1
	ngspice -v | head -2 | tail -1
	yosys -V

pdk:
	git clone --depth 1 https://github.com/google/skywater-pdk-libs-sky130_fd_pr.git $(SKY_LIBS) || true
	ngspice/patch_pdk_for_ngspice.sh $(SKY_LIBS)
	for c in tt ff ss fs sf; do $(PY) ngspice/flatten_models.py $(SKY_LIBS) $$c ngspice/decks/flat/sky130_$$c.lib; done

sweep:
	mkdir -p logs ngspice/decks/flat
	cd ngspice && OMP_NUM_THREADS=1 $(PY) run_sweep.py ../calib/data/sweep_raw.csv --plan full --jobs 1 > ../logs/sweep_full.log 2>&1

fit:
	cd calib && $(PY) fit.py

validate:
	cd calib && $(PY) validate.py

figures:
	cd calib && $(PY) plots.py

rtl-unit:
	mkdir -p $(SCRATCH)
	@for t in $(TBS); do \
	  m=$$(basename $$t .v); \
	  [ "$$m" = "tb_sensor_top" ] && continue; \
	  $(IVERILOG) -g2005 -o $(SCRATCH)/$$m -s $$m $$t $(RTL) && $(VVP) -n $(SCRATCH)/$$m | grep -E "errors=|FAIL" ; \
	done

cosim:
	cd calib && $(PY) rtl_cosim.py prepare
	mkdir -p sim
	cd tb && $(IVERILOG) -g2005 -o ../sim/tb_sensor_top -s tb_sensor_top tb_sensor_top.v $(addprefix ../,$(RTL)) && $(VVP) -n ../sim/tb_sensor_top
	cd calib && $(PY) rtl_cosim.py check

rtl-top: cosim

rtl: rtl-unit cosim

all: setup fit validate figures rtl

clean:
	rm -rf sim/unit sim/tb_sensor_top sim/rtl_results.txt tb/generated/stimulus.txt
