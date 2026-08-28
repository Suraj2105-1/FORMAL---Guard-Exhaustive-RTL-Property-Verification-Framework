# =============================================================================
# Project: FORMAL-Guard (Exhaustive RTL Property Verification Framework)
# Description: Makefile for Simulation, Formal Proofs, and Metrics Generation
# =============================================================================

PYTHON ?= python
IVERILOG ?= iverilog
VVP ?= vvp
SBY ?= sby

.PHONY: all sim formal proof clean help

all: run_all

help:
	@echo "FORMAL-Guard Verification Targets:"
	@echo "  make sim        - Run Directed & Constrained-Random RTL Simulation"
	@echo "  make formal     - Run SMT/SymbiYosys Formal Property Verification"
	@echo "  make run_all    - Execute Master 4-Phase DV Pipeline"
	@echo "  make sby        - Run Native SymbiYosys Formal Flows"
	@echo "  make clean      - Clean temporary logs and waveforms"

sim:
	$(PYTHON) scripts/run_simulation.py

formal:
	$(PYTHON) scripts/run_formal.py

run_all:
	$(PYTHON) scripts/run_all.py

sby:
	$(SBY) -f formal/formal_guard.sby

clean:
	rm -rf sim_build *.vcd formal_guard_*
