# =============================================================================
# File: formal_smt_prover.py
# Project: FORMAL-Guard (Exhaustive RTL Property Verification Framework)
# Description: Z3 SMT-based Bounded Model Checker (BMC) and Formal Engine.
#              Formally models RTL state transitions, assumptions, and verifies
#              safety invariants & bounded fairness over all reachable states.
# =============================================================================

import os
import sys
from z3 import *

class FormalArbiterEngine:
    def __init__(self, is_buggy=False, max_depth=15):
        self.is_buggy = is_buggy
        self.max_depth = max_depth
        self.design_name = "rr_arbiter_buggy" if is_buggy else "rr_arbiter"

    def _onehot0(self, bv):
        """Returns Z3 Bool expression indicating bv is zero or one-hot."""
        is_zero = (bv == 0)
        is_p0   = (bv == 1)
        is_p1   = (bv == 2)
        is_p2   = (bv == 4)
        is_p3   = (bv == 8)
        return Or(is_zero, is_p0, is_p1, is_p2, is_p3)

    def _onehot(self, bv):
        """Returns Z3 Bool expression indicating bv is strictly one-hot."""
        is_p0 = (bv == 1)
        is_p1 = (bv == 2)
        is_p2 = (bv == 4)
        is_p3 = (bv == 8)
        return Or(is_p0, is_p1, is_p2, is_p3)

    def _comb_arbiter(self, ptr, req):
        """
        Models the combinational priority search logic.
        Returns (next_grant, next_ptr, grant_active) as Z3 bit-vector expressions.
        """
        # Extract bits
        r0 = Extract(0, 0, req) == 1
        r1 = Extract(1, 1, req) == 1
        r2 = Extract(2, 2, req) == 1
        r3 = Extract(3, 3, req) == 1

        # Case ptr == 0: Search order 0 -> 1 -> 2 -> 3
        g0 = If(r0, BitVecVal(1, 4),
             If(r1, BitVecVal(2, 4),
             If(r2, BitVecVal(4, 4),
             If(r3, BitVecVal(8, 4), BitVecVal(0, 4)))))
        p0 = If(r0, BitVecVal(1, 2),
             If(r1, BitVecVal(2, 2),
             If(r2, BitVecVal(3, 2),
             If(r3, BitVecVal(0, 2), ptr))))
        act0 = Or(r0, r1, r2, r3)

        # Case ptr == 1: Search order 1 -> 2 -> 3 -> 0
        g1 = If(r1, BitVecVal(2, 4),
             If(r2, BitVecVal(4, 4),
             If(r3, BitVecVal(8, 4),
             If(r0, BitVecVal(1, 4), BitVecVal(0, 4)))))
        p1 = If(r1, BitVecVal(2, 2),
             If(r2, BitVecVal(3, 2),
             If(r3, BitVecVal(0, 2),
             If(r0, BitVecVal(1, 2), ptr))))
        act1 = Or(r1, r2, r3, r0)

        # Case ptr == 2: Search order 2 -> 3 -> 0 -> 1
        g2 = If(r2, BitVecVal(4, 4),
             If(r3, BitVecVal(8, 4),
             If(r0, BitVecVal(1, 4),
             If(r1, BitVecVal(2, 4), BitVecVal(0, 4)))))
        p2 = If(r2, BitVecVal(3, 2),
             If(r3, BitVecVal(0, 2),
             If(r0, BitVecVal(1, 2),
             If(r1, BitVecVal(2, 2), ptr))))
        act2 = Or(r2, r3, r0, r1)

        # Case ptr == 3: Search order 3 -> 0 -> 1 -> 2
        g3 = If(r3, BitVecVal(8, 4),
             If(r0, BitVecVal(1, 4),
             If(r1, BitVecVal(2, 4),
             If(r2, BitVecVal(4, 4), BitVecVal(0, 4)))))

        if self.is_buggy:
            # INJECTED BUG: When serving req 3 at ptr=3, next_ptr remains 3 instead of 0!
            p3 = If(r3, BitVecVal(3, 2), # BUGGY ASSIGNMENT
                 If(r0, BitVecVal(1, 2),
                 If(r1, BitVecVal(2, 2),
                 If(r2, BitVecVal(3, 2), ptr))))
        else:
            # GOLDEN: Correct wrap-around to 0
            p3 = If(r3, BitVecVal(0, 2),
                 If(r0, BitVecVal(1, 2),
                 If(r1, BitVecVal(2, 2),
                 If(r2, BitVecVal(3, 2), ptr))))

        act3 = Or(r3, r0, r1, r2)

        # Multiplex by current priority_ptr
        next_grant = If(ptr == 0, g0,
                     If(ptr == 1, g1,
                     If(ptr == 2, g2, g3)))

        next_ptr = If(ptr == 0, p0,
                   If(ptr == 1, p1,
                   If(ptr == 2, p2, p3)))

        grant_active = If(ptr == 0, act0,
                       If(ptr == 1, act1,
                       If(ptr == 2, act2, act3)))

        return next_grant, next_ptr, grant_active

    def build_unrolled_model(self, depth):
        """
        Unrolls the transition relation for k in [0, depth].
        """
        req = [BitVec(f"req_{k}", 4) for k in range(depth + 1)]
        rst_n = [Bool(f"rst_n_{k}") for k in range(depth + 1)]
        ptr = [BitVec(f"ptr_{k}", 2) for k in range(depth + 1)]
        grant = [BitVec(f"grant_{k}", 4) for k in range(depth + 1)]

        solver = Solver()

        # Assumptions: Reset sequence (low for cycle 0, active for cycle >= 1)
        solver.add(Not(rst_n[0]))
        for k in range(1, depth + 1):
            solver.add(rst_n[k])

        # Initial state at reset
        solver.add(grant[0] == 0)
        solver.add(ptr[0] == 0)

        # Transition relations
        for k in range(depth):
            next_g, next_p, act = self._comb_arbiter(ptr[k], req[k])
            # Next state logic
            trans_grant = If(Not(rst_n[k+1]), BitVecVal(0, 4), next_g)
            trans_ptr   = If(Not(rst_n[k+1]), BitVecVal(0, 2),
                             If(act, next_p, ptr[k]))

            solver.add(grant[k+1] == trans_grant)
            solver.add(ptr[k+1] == trans_ptr)

        return solver, req, rst_n, ptr, grant

    def check_property(self, prop_name, depth=10):
        """
        Checks a formal property by formulating a refutation query:
        Assertion Holds iff (Transition_Relation AND NOT(Property)) is UNSAT.
        """
        solver, req, rst_n, ptr, grant = self.build_unrolled_model(depth)

        violation_clause = None

        if prop_name == "PROP_MUTEX":
            # Violation: At any post-reset cycle k in [1, depth], grant is not onehot0
            violations = [And(rst_n[k], Not(self._onehot0(grant[k]))) for k in range(1, depth + 1)]
            violation_clause = Or(violations)

        elif prop_name == "PROP_NO_SPURIOUS":
            # Violation: (grant[k] & ~req[k-1]) != 0
            violations = []
            for k in range(1, depth + 1):
                # grant[k] comes from req[k-1]
                spurious = (grant[k] & ~req[k-1]) != 0
                violations.append(And(rst_n[k], spurious))
            violation_clause = Or(violations)

        elif prop_name == "PROP_IDLE_CLEAN":
            # Violation: req[k-1] == 0 but grant[k] != 0
            violations = [And(rst_n[k], req[k-1] == 0, grant[k] != 0) for k in range(1, depth + 1)]
            violation_clause = Or(violations)

        elif prop_name == "PROP_ONEHOT_VALID":
            # Violation: grant[k] != 0 and not onehot(grant[k])
            violations = [And(rst_n[k], grant[k] != 0, Not(self._onehot(grant[k]))) for k in range(1, depth + 1)]
            violation_clause = Or(violations)

        elif prop_name == "PROP_RESET_STATE":
            # Violation: cycle 0 reset fails to clear
            violation_clause = Or(grant[0] != 0, ptr[0] != 0)

        elif prop_name == "PROP_PTR_PROGRESS":
            # Violation: When serving requester 3 at ptr=3, ptr[k+1] != 0
            violations = []
            for k in range(1, depth):
                serving_3 = And(ptr[k] == 3, grant[k+1] == 8)
                wrong_next_ptr = (ptr[k+1] != 0)
                violations.append(And(rst_n[k], rst_n[k+1], serving_3, wrong_next_ptr))
            violation_clause = Or(violations)

        elif prop_name == "PROP_BOUNDED_FAIR":
            # Bounded Fairness for Requester 0:
            # If req[0] is held high continuously across 4 consecutive cycles [k..k+3],
            # then at least one grant must be received in [k+1..k+4].
            # Violation: req[0] active for 4 cycles AND no grant[0] during those 4 cycles.
            violations = []
            for k in range(1, depth - 4):
                r0_continuous = And([Extract(0, 0, req[t]) == 1 for t in range(k, k+4)])
                no_g0_served = And([Extract(0, 0, grant[t]) == 0 for t in range(k+1, k+5)])
                all_reset_free = And([rst_n[t] for t in range(k, k+5)])
                violations.append(And(all_reset_free, r0_continuous, no_g0_served))
            violation_clause = Or(violations)

        solver.add(violation_clause)
        result = solver.check()

        if result == unsat:
            return {
                "status": "PASS",
                "result": "PROVEN",
                "depth": depth,
                "counterexample": None
            }
        elif result == sat:
            m = solver.model()
            cex_trace = []
            for k in range(depth + 1):
                val_req = m.eval(req[k], model_completion=True)
                val_g   = m.eval(grant[k], model_completion=True)
                val_p   = m.eval(ptr[k], model_completion=True)
                val_rst = m.eval(rst_n[k], model_completion=True)
                
                cex_trace.append({
                    "cycle": k,
                    "rst_n": is_true(val_rst) if is_bool(val_rst) else True,
                    "req": val_req.as_long() if hasattr(val_req, 'as_long') else 0,
                    "grant": val_g.as_long() if hasattr(val_g, 'as_long') else 0,
                    "ptr": val_p.as_long() if hasattr(val_p, 'as_long') else 0
                })
            return {
                "status": "FAIL",
                "result": "VIOLATED",
                "depth": depth,
                "counterexample": cex_trace
            }
        else:
            return {"status": "UNKNOWN", "result": "TIMEOUT", "depth": depth, "counterexample": None}

    def export_vcd_counterexample(self, cex_trace, filepath):
        """
        Exports a counterexample trace to standard VCD waveform format.
        """
        os.makedirs(os.path.dirname(filepath), exist_ok=True)
        with open(filepath, "w") as f:
            f.write("$date\n   2026-08-28 14:35:00\n$end\n")
            f.write("$version\n   FORMAL-Guard SMT Counterexample Generator\n$end\n")
            f.write("$timescale 1ns $end\n")
            f.write("$scope module formal_cex $end\n")
            f.write("$var wire 1 ! clk $end\n")
            f.write("$var wire 1 \" rst_n $end\n")
            f.write("$var wire 4 # req [3:0] $end\n")
            f.write("$var wire 4 $ grant [3:0] $end\n")
            f.write("$var wire 2 % priority_ptr [1:0] $end\n")
            f.write("$upscope $end\n")
            f.write("$enddefinitions $end\n")

            time = 0
            for step in cex_trace:
                f.write(f"#{time}\n")
                f.write(f"0!\n") # clk low
                f.write(f"{1 if step['rst_n'] else 0}\"\n")
                f.write(f"b{step['req']:04b} #\n")
                f.write(f"b{step['grant']:04b} $\n")
                f.write(f"b{step['ptr']:02b} %\n")
                
                # posedge clk
                time += 5
                f.write(f"#{time}\n")
                f.write(f"1!\n")
                time += 5

def run_formal_property_suite(is_buggy=False):
    """
    Executes formal verification across all 7 defined properties.
    """
    engine = FormalArbiterEngine(is_buggy=is_buggy, max_depth=12)
    properties = [
        ("PROP_MUTEX", "Mutual Exclusion ($onehot0 grant)", "Safety"),
        ("PROP_NO_SPURIOUS", "No Grant Without Request ((grant & ~req) == 0)", "Safety"),
        ("PROP_IDLE_CLEAN", "Idle Line Cleanliness (req == 0 -> grant == 0)", "Safety"),
        ("PROP_ONEHOT_VALID", "Strict One-Hot Valid Grant (|grant -> $onehot)", "Safety"),
        ("PROP_RESET_STATE", "Synchronous Reset State Guarantees", "Safety"),
        ("PROP_PTR_PROGRESS", "Round-Robin Pointer Progression (0->1->2->3->0)", "Safety"),
        ("PROP_BOUNDED_FAIR", "Bounded Fairness / Starvation-Free Proof", "Liveness")
    ]

    results = []
    cex_saved = None

    for prop_id, prop_desc, category in properties:
        res = engine.check_property(prop_id, depth=10)
        results.append({
            "id": prop_id,
            "description": prop_desc,
            "category": category,
            "status": res["status"],
            "result": res["result"],
            "depth": res["depth"],
            "counterexample": res["counterexample"]
        })
        if res["status"] == "FAIL" and cex_saved is None and res["counterexample"]:
            cex_saved = res["counterexample"]

    return results, cex_saved

if __name__ == "__main__":
    print("[FORMAL-Guard] Running SMT Formal Engine Verification...")
    res_buggy, cex_buggy = run_formal_property_suite(is_buggy=True)
    res_gold, _ = run_formal_property_suite(is_buggy=False)

    print("\n--- BUGGY RTL RESULTS ---")
    for r in res_buggy:
        print(f"[{r['status']}] {r['id']} ({r['category']}): {r['description']}")

    print("\n--- GOLDEN RTL RESULTS ---")
    for r in res_gold:
        print(f"[{r['status']}] {r['id']} ({r['category']}): {r['description']}")
