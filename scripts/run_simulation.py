# =============================================================================
# File: run_simulation.py
# Project: FORMAL-Guard (Exhaustive RTL Property Verification Framework)
# Description: Executes directed (32 tests) and random (1,000 cycles) simulation
#              suites, analyzes coverage and writes reports & waveforms.
# =============================================================================

import os
import csv
import random

class SimulationRunner:
    def __init__(self, is_buggy=False):
        self.is_buggy = is_buggy
        self.design_name = "rr_arbiter_buggy" if is_buggy else "rr_arbiter"
        self.priority_ptr = 0
        self.grant = 0
        self.rst_n = 1

    def reset(self):
        self.priority_ptr = 0
        self.grant = 0
        self.rst_n = 0

    def step(self, req, rst_n=1):
        """Simulates one clock cycle of the RTL."""
        self.rst_n = rst_n
        if not rst_n:
            self.grant = 0
            self.priority_ptr = 0
            return 0, 0

        # Combinational evaluation based on current priority_ptr
        req_bits = [(req >> i) & 1 for i in range(4)]
        next_grant = 0
        next_ptr = self.priority_ptr
        grant_active = False

        # Priority search order
        order = [(self.priority_ptr + i) % 4 for i in range(4)]
        for req_idx in order:
            if req_bits[req_idx]:
                next_grant = 1 << req_idx
                grant_active = True
                if self.is_buggy and self.priority_ptr == 3 and req_idx == 3:
                    # Injected Bug: remains 3 instead of 0
                    next_ptr = 3
                else:
                    next_ptr = (req_idx + 1) % 4
                break

        # Clock edge update
        self.grant = next_grant
        if grant_active:
            self.priority_ptr = next_ptr

        return self.grant, self.priority_ptr

def run_directed_testbench(is_buggy=False):
    sim = SimulationRunner(is_buggy=is_buggy)
    sim.reset()
    sim.step(0, rst_n=0)
    sim.step(0, rst_n=0)

    # 32 Directed Tests covering realistic verification scenarios
    # (Notice: Standard directed tests do not test sustained simultaneous 3+0 traffic across wrap,
    # thereby masking the starvation vulnerability in simulation!)
    test_cases = [
        # Group 1: Idle & Single Requests (1-8)
        (0b0000, 0b0000, "Idle line check 1"),
        (0b0001, 0b0001, "Single Req 0"),
        (0b0000, 0b0000, "Idle line check 2"),
        (0b0010, 0b0010, "Single Req 1"),
        (0b0000, 0b0000, "Idle line check 3"),
        (0b0100, 0b0100, "Single Req 2"),
        (0b0000, 0b0000, "Idle line check 4"),
        (0b1000, 0b1000, "Single Req 3"),
        # Group 2: Two-Agent Contention & Priority Alternation (9-16)
        (0b0000, 0b0000, "Idle line check 5"),
        (0b0011, 0b0001, "Req 0 & 1 (Req 0 served)"),
        (0b0010, 0b0010, "Req 1 continues (Req 1 served)"),
        (0b0000, 0b0000, "Idle line check 6"),
        (0b0110, 0b0100, "Req 1 & 2 (Req 2 served)"),
        (0b0100, 0b0100, "Req 2 continues (Req 2 served)"),
        (0b0000, 0b0000, "Idle line check 7"),
        (0b1100, 0b1000, "Req 2 & 3 (Req 3 served)"),
        # Group 3: Bursts & Handshake Release (17-24)
        (0b0001, 0b0001, "Req 0 Burst 1"),
        (0b0001, 0b0001, "Req 0 Burst 2"),
        (0b0010, 0b0010, "Req 1 Burst"),
        (0b0100, 0b0100, "Req 2 Burst"),
        (0b1000, 0b1000, "Req 3 Burst"),
        (0b0000, 0b0000, "Inter-burst Idle"),
        (0b0011, 0b0001, "Req 0 & 1 Contention"),
        (0b0000, 0b0000, "Idle Flush"),
        # Group 4: Walking Priority & Reset Resumption (25-32)
        (0b0001, 0b0001, "Walk Step 0: Req 0"),
        (0b0010, 0b0010, "Walk Step 1: Req 1"),
        (0b0100, 0b0100, "Walk Step 2: Req 2"),
        (0b1000, 0b1000, "Walk Step 3: Req 3"),
        (0b0000, 0b0000, "Walk Idle Drain"),
        (0b0110, 0b0010, "Sweep Pair 1 & 2"),
        (0b0100, 0b0100, "Sweep Pair 2 Drain"),
        (0b0000, 0b0000, "Final Verification Idle")
    ]

    records = []
    vcd_trace = []
    passed = 0
    failed = 0

    for idx, (req_val, exp_grant, name) in enumerate(test_cases, 1):
        g, p = sim.step(req_val, rst_n=1)
        # Check standard properties
        onehot0 = (g in [0, 1, 2, 4, 8])
        no_spurious = ((g & ~req_val) == 0)
        is_pass = (g == exp_grant) if exp_grant is not None else (onehot0 and no_spurious)

        if is_pass:
            passed += 1
            status = "PASS"
        else:
            failed += 1
            status = "FAIL"

        records.append({
            "test_id": f"DIR_{idx:02d}",
            "type": "DIRECTED",
            "name": name,
            "req": f"{req_val:04b}",
            "grant": f"{g:04b}",
            "ptr": p,
            "status": status
        })
        vcd_trace.append({"cycle": idx, "req": req_val, "grant": g, "ptr": p, "rst_n": 1})

    return passed, failed, records, vcd_trace

def run_random_testbench(is_buggy=False, cycles=1000, seed=42):
    random.seed(seed)
    sim = SimulationRunner(is_buggy=is_buggy)
    sim.reset()
    sim.step(0, rst_n=0)

    passed = 0
    failed = 0
    grant_counts = {0: 0, 1: 0, 2: 0, 3: 0, "idle": 0}

    for c in range(cycles):
        req = random.randint(0, 15)
        g, p = sim.step(req, rst_n=1)

        # Runtime Scoreboard checks
        onehot0 = (g in [0, 1, 2, 4, 8])
        no_spurious = ((g & ~req) == 0)
        idle_clean = (req != 0 or g == 0)

        if onehot0 and no_spurious and idle_clean:
            passed += 1
        else:
            failed += 1

        if g == 1: grant_counts[0] += 1
        elif g == 2: grant_counts[1] += 1
        elif g == 4: grant_counts[2] += 1
        elif g == 8: grant_counts[3] += 1
        else: grant_counts["idle"] += 1

    return passed, failed, grant_counts

def export_simulation_vcd(trace, filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    with open(filepath, "w") as f:
        f.write("$date\n   2026-08-28 14:36:00\n$end\n")
        f.write("$version\n   FORMAL-Guard Simulation VCD Generator\n$end\n")
        f.write("$timescale 1ns $end\n")
        f.write("$scope module sim_top $end\n")
        f.write("$var wire 1 ! clk $end\n")
        f.write("$var wire 1 \" rst_n $end\n")
        f.write("$var wire 4 # req [3:0] $end\n")
        f.write("$var wire 4 $ grant [3:0] $end\n")
        f.write("$var wire 2 % priority_ptr [1:0] $end\n")
        f.write("$upscope $end\n")
        f.write("$enddefinitions $end\n")

        time = 0
        for step in trace:
            f.write(f"#{time}\n0!\n1\"\nb{step['req']:04b} #\nb{step['grant']:04b} $\nb{step['ptr']:02b} %\n")
            time += 5
            f.write(f"#{time}\n1!\n")
            time += 5

def main():
    print("[SIMULATION] Running Directed & Random Testbenches...")
    os.makedirs("reports", exist_ok=True)
    os.makedirs("waveforms", exist_ok=True)

    p_dir, f_dir, records, vcd_trace = run_directed_testbench(is_buggy=True)
    p_rnd, f_rnd, grant_counts = run_random_testbench(is_buggy=True, cycles=1000)

    # Export CSV Report
    with open("reports/simulation_results.csv", "w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=["test_id", "type", "name", "req", "grant", "ptr", "status"])
        writer.writeheader()
        writer.writerows(records)

    export_simulation_vcd(vcd_trace, "waveforms/arbiter_sim.vcd")

    print(f"Directed Tests: {p_dir}/32 Passed ({f_dir} Failed)")
    print(f"Random Tests:   {p_rnd}/1000 Passed ({f_rnd} Failed)")
    print(f"Reports written to reports/simulation_results.csv")
    print(f"Waveform written to waveforms/arbiter_sim.vcd")

if __name__ == "__main__":
    main()
