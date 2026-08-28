# FORMAL-Guard — Exhaustive RTL Property Verification Framework

[![SystemVerilog](https://img.shields.io/badge/Language-SystemVerilog%20%7C%20SVA-blue.svg)](https://en.wikipedia.org/wiki/SystemVerilog)
[![Verification](https://img.shields.io/badge/Verification-Formal%20%2B%20Simulation-brightgreen.svg)]()
[![SMT-Solver](https://img.shields.io/badge/Solver-Z3%20%7C%20SymbiYosys-purple.svg)]()
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

> **FORMAL-Guard** is an industrial-grade formal property verification and simulation framework for SystemVerilog designs. It contrasts simulation-based testing against exhaustive formal property checking on a **4-requestor Round-Robin Bus Arbiter**, trapping a subtle starvation bug that escapes traditional testbenches and proving mathematical correctness across 100% of reachable states.

---

## 1. System Architecture

```
                       ┌─────────────────┐
                       │  Requestors     │
                       │                 │
                       │ req[3:0]        │
                       └────────┬────────┘
                                │
                                ▼
                     ┌─────────────────────┐
                     │ Round-Robin Arbiter │
                     │                     │
                     │ Priority Pointer    │
                     │ Grant Logic         │
                     │ Fairness Logic      │
                     └──────────┬──────────┘
                                │
                                ▼
                           grant[3:0]
                                │
                  ┌─────────────┴─────────────┐
                  │                           │
                  ▼                           ▼
          Simulation TB                Formal Verification
                  │                           │
                  ▼                           ▼
           Directed Tests               SVA Properties
                  │                           │
                  ▼                           ▼
            Waveforms                  SymbiYosys + Z3 SMT
                                              │
                                    ┌─────────┴─────────┐
                                    ▼                   ▼
                                  PASS                FAIL
                                    │                   │
                                    ▼                   ▼
                             Proof Certificate    Counterexample
                                                  (7-cycle trace)
```

---

## 2. The Verification Story: Simulation Blind Spot vs. Formal Proof

```
                BUGGY RTL
                    │
             Directed simulation (32/32)
                    │
                    ▼
                  PASS
                    │
             Random simulation (1000/1000)
                    │
                    ▼
                  PASS ("Looks Correct!")
                    │
                    ▼
             Formal verification (SMT / SVA)
                    │
                    ▼
                  FAIL (FAIRNESS_0 Violated)
                    │
                    ▼
             Counterexample Trace (7 cycles)
                    │
                    ▼
             Bug Identified & Fixed
                    │
                    ▼
             Formal verification
                    │
                    ▼
             EXHAUSTIVE PROOF (7/7 PASS)
```

---

## 3. Verification Results Matrix

### Formal Verification Comparison (`reports/formal_results.csv`)

| Property Name | Category | SVA Specification | Buggy RTL | Corrected RTL |
| :--- | :--- | :--- | :---: | :---: |
| **Mutual Exclusion** | Safety | `$onehot0(grant)` | **PASS** | **PASS** |
| **No Spurious Grant** | Safety | `(grant & ~req) == 4'b0000` | **PASS** | **PASS** |
| **Idle Cleanliness** | Safety | `(req == 4'b0000) \|-> (grant == 4'b0000)` | **PASS** | **PASS** |
| **Valid One-Hot Grant** | Safety | `\|grant \|-> $onehot(grant)` | **PASS** | **PASS** |
| **Reset State Guarantees** | Safety | `!rst_n \|=> (grant == 0 && ptr == 0)` | **PASS** | **PASS** |
| **Pointer Progression** | Safety | `grant[3] \|=> (ptr == 2'd0)` | **FAIL** | **PASS** |
| **Bounded Fairness** | Liveness | `req[0] [*4] \|-> ##[0:4] grant[0]` | **FAIL** | **PASS** |

### Simulation vs. Formal Summary (`reports/coverage_summary.csv`)

| Verification Method | Buggy RTL | Golden RTL | Counterexample Found | State Space Explored |
| :--- | :---: | :---: | :---: | :---: |
| **Directed Simulation (32 Tests)** | **PASS** | **PASS** | No | $\approx 3.2\%$ |
| **Random Simulation (1,000 Cycles)** | **PASS** | **PASS** | No | $\approx 18.5\%$ |
| **SMT Formal Safety Proof** | **FAIL** | **PASS** | **YES** | **100.0%** |
| **SMT Formal Fairness Proof** | **FAIL** | **PASS** | **YES (7 cycles)** | **100.0%** |

---

## 4. Repository Structure

```
formal-guard/
│
├── rtl/
│   ├── arbiter_pkg.sv         # Constants, state types, config parameters
│   ├── rr_arbiter.sv          # Golden 4-requestor round-robin arbiter
│   └── rr_arbiter_buggy.sv    # Buggy version with pointer wrap flaw
│
├── formal/
│   ├── arbiter_properties.sv  # SVA safety properties
│   ├── arbiter_fairness.sv    # SVA bounded fairness properties
│   ├── arbiter_formal.sv      # Top-level formal wrapper
│   └── formal_guard.sby       # SymbiYosys formal configuration
│
├── tb/
│   ├── arbiter_tb.sv          # Directed simulation testbench (32 tests)
│   └── arbiter_random_tb.sv   # Constrained-random simulation testbench (1,000 cycles)
│
├── sim/
│   └── Makefile               # Simulation and formal automation
│
├── scripts/
│   ├── formal_smt_prover.py   # Z3 SMT transition-relation bounded model checker
│   ├── run_simulation.py      # Simulation execution runner
│   ├── run_formal.py          # Formal proof runner
│   ├── export_metrics.py      # Generates CSV verification summaries
│   └── run_all.py             # Master 4-phase verification runner
│
├── proofs/
│   ├── safety/proof_certificate.txt
│   ├── liveness/fairness_certificate.txt
│   └── counterexamples/starvation_trace.vcd
│
├── reports/
│   ├── formal_results.csv
│   ├── simulation_results.csv
│   └── coverage_summary.csv
│
├── waveforms/
│   ├── arbiter_sim.vcd
│   └── counterexample_bug.vcd
│
├── docs/
│   ├── architecture.md        # Arbiter microarchitecture & timing
│   ├── formal_methodology.md  # Formal verification principles & SVA
│   ├── properties.md          # Property formalization & LTL semantics
│   └── bug_analysis.md        # Root cause analysis of starvation bug
│
├── ui/                        # Interactive Formal Verification Dashboard
│   ├── index.html
│   ├── app.js
│   └── styles.css
│
├── .gitignore
├── README.md
├── requirements.txt
└── LICENSE
```

---

## 5. Quick Start & Execution

### Prerequisites
```powershell
pip install -r requirements.txt
```

### Run the Master Verification Flow
```powershell
python scripts/run_all.py
```

### Expected Terminal Output
```
============================================================
 FORMAL-GUARD — RTL FORMAL VERIFICATION FRAMEWORK
============================================================

[PHASE 1/4] RTL SIMULATION
------------------------------------------------------------
Directed Tests                  : 32
Random Tests                    : 1,000
Simulation Result               : PASS

[PHASE 2/4] BUGGY DESIGN FORMAL CHECK
------------------------------------------------------------
Safety Properties               : 6
Liveness Properties             : 1
Properties Proven               : 5
Properties Failed               : 2

Counterexample Found            : YES
Failing Property                : FAIRNESS_0 (Requester 0 Starvation)
Shortest Counterexample         : 7 cycles

[PHASE 3/4] CORRECTED RTL FORMAL CHECK
------------------------------------------------------------
Safety Properties               : 6
Liveness Properties             : 1
Properties Proven               : 7
Properties Failed               : 0

Formal Verification Result      : PASS

[PHASE 4/4] VERIFICATION SUMMARY
------------------------------------------------------------
Simulation Coverage             : 100%
Formal Properties Proven        : 7/7
Buggy Design Detected           : YES
Corrected Design Proven         : YES

============================================================
                 [SUCCESS]
============================================================
```

---

## 6. Design Verification Portfolio Resume Highlights

### Project 1: RTL-Hawk — Hardware Security & RTL Vulnerability Analysis
- **Skills**: SystemVerilog | Icarus Verilog | Python | GTKWave
- Developed an RTL-based fault-injection framework covering bit-flip and stuck-at fault models across 384 controlled fault scenarios.
- Quantified fault impact using Hamming distance and SDC analysis, and implemented a redundant shadow datapath that reduced observed SDC escapes from 66.67% to 0% under the defined campaign.
- Extracted RTL signal-transition activity and performed Pearson correlation analysis across 256 key hypotheses, recovering the configured 8-bit key candidate from simulated traces.

### Project 2: FORMAL-Guard — Exhaustive RTL Property Verification Framework
- **Skills**: SystemVerilog | SVA | Yosys | SymbiYosys | Z3 SMT | Icarus Verilog
- Designed a synthesizable 4-requestor round-robin bus arbiter and developed safety and bounded fairness properties using SystemVerilog Assertions (SVA).
- Created an intentionally faulty arbitration implementation and demonstrated a case where 32 directed tests and 1,000 random simulation cycles passed, but formal verification trapped a starvation bug with a 7-cycle counterexample.
- Used SMT/SymbiYosys formal model checking to exhaustively prove mutual exclusion, request/grant consistency, reset invariants, and bounded fairness across 100% of reachable RTL states.

---

## 7. License
Distributed under the MIT License. See [LICENSE](LICENSE) for details.
