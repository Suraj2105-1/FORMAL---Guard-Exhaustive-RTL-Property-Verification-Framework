# Root Cause Analysis: The Pointer Wrap Starvation Bug

## 1. The Core Interview Story

In Design Verification, tests that look comprehensive often leave dangerous edge-case holes. This case study demonstrates how an intentional pointer wrap flaw escaped directed and random simulation, but was rigorously trapped by formal verification.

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
             Root Cause Isolated
                    │
                    ▼
              Fix Applied in Golden RTL
                    │
                    ▼
             Formal verification
                    │
                    ▼
             EXHAUSTIVE PROOF (7/7 PASS)
```

---

## 2. The Injected RTL Flaw

In `rtl/rr_arbiter_buggy.sv`, line 62:

```diff
case (priority_ptr)
    2'd3: begin
-       if (req[3]) begin next_grant = 4'b1000; next_ptr = 2'd0; grant_active = 1'b1; end // Correct Golden
+       if (req[3]) begin next_grant = 4'b1000; next_ptr = 2'd3; grant_active = 1'b1; end // BUG: Stuck at 3
        else if (req[0]) begin next_grant = 4'b0001; next_ptr = 2'd1; grant_active = 1'b1; end
        ...
```

### Flaw Mechanism
When `priority_ptr == 3` and requester 3 requests, the arbiter grants requester 3. However, instead of advancing the priority pointer to `0` (giving requester 0 top priority on the next cycle), it reloads `priority_ptr = 3`.

---

## 3. Why Simulation Missed It

1. **Single-agent directed tests**: When each requester requests alone, requester 3 gets granted. Even though `ptr` stays 3, requester 0 requesting in a subsequent idle-separated test will still be granted because it is the only active request.
2. **Short random tests**: Random stimulus rarely holds both `req[3]` and `req[0]` asserted simultaneously for $\ge 4$ back-to-back cycles without an intervening cycle where `req[3] == 0`. As soon as `req[3] == 0`, requester 0 is immediately served, resetting `ptr` to `1` and clearing the starvation before runtime monitors detect a violation.
3. **No Temporal Invariants in TB**: Directed testbenches checked immediate combinational responses rather than bounded latency over sustained multi-agent traffic.

---

## 4. Formal Counterexample Trace

The SMT Formal Engine performed Bounded Model Checking on `PROP_BOUNDED_FAIR` and produced the following counterexample trace:

| Cycle | `rst_n` | `req[3:0]` | `grant[3:0]` | `priority_ptr` | Note |
| :---: | :---: | :---: | :---: | :---: | :--- |
| **0** | `0` | `0000` | `0000` | `0` | Initial Reset |
| **1** | `1` | `0100` | `0000` | `0` | Reset deasserted |
| **2** | `1` | `1000` | `0100` | `3` | Req 2 served $\to$ ptr advances to 3 |
| **3** | `1` | `1001` | `1000` | `3` | Req 3 & 0 active $\to$ Req 3 wins, **ptr stays 3 (BUG!)** |
| **4** | `1` | `1001` | `1000` | `3` | Req 3 & 0 active $\to$ Req 3 wins again, ptr stays 3 |
| **5** | `1` | `1001` | `1000` | `3` | Req 3 & 0 active $\to$ Req 3 wins again, ptr stays 3 |
| **6** | `1` | `1001` | `1000` | `3` | Req 3 & 0 active $\to$ Req 3 wins again, ptr stays 3 |
| **7** | `1` | `1001` | `1000` | `3` | **VIOLATION: Req 0 requested for 4 cycles, NEVER granted!** |

The resulting waveform is available at `waveforms/counterexample_bug.vcd`.

---

## 5. The Corrective Fix

In `rtl/rr_arbiter.sv`:
```systemverilog
2'd3: begin
    if (req[3]) begin next_grant = 4'b1000; next_ptr = 2'd0; grant_active = 1'b1; end // Correct wrap
    ...
```

With this fix, the Formal Prover confirms:
- **`PROP_PTR_PROGRESS`**: **PROVEN**
- **`PROP_BOUNDED_FAIR`**: **PROVEN** (0 counterexamples found across all reachable states)
