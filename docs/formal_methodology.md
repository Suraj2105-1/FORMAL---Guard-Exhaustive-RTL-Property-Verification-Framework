# Formal Verification Methodology: Exhaustive RTL Proofs vs. Simulation

## 1. Simulation vs. Formal Verification Paradigm

In standard Design Verification (DV), simulation and formal verification serve complementary purposes:

```
                    ┌──────────────────────────────────────────┐
                    │        Design Verification Space         │
                    │                                          │
                    │   ┌──────────────────┐                   │
                    │   │    Simulation    │                   │
                    │   │  (Sparse Traces) │                   │
                    │   │   • Directed     │                   │
                    │   │   • Random       │                   │
                    │   └────────┬─────────┘                   │
                    │            │                             │
                    │            ▼                             │
                    │   Can Prove Presence of Bugs             │
                    │   CANNOT Prove Absence of Bugs           │
                    │                                          │
                    │   ┌──────────────────┐                   │
                    │   │ Formal Prover    │                   │
                    │   │ (All State Space)│                   │
                    │   │   • BMC / SMT    │                   │
                    │   │   • k-Induction  │                   │
                    │   └────────┬─────────┘                   │
                    │            │                             │
                    │            ▼                             │
                    │   EXHAUSTIVE PROOF OF CORRECTNESS        │
                    │   Catches Corner Cases & Starvation      │
                    └──────────────────────────────────────────┘
```

### Key Differences

| Feature | Simulation Verification | Formal Verification |
| :--- | :--- | :--- |
| **Input Generation** | Concrete test vectors (directed or pseudo-random) | Symbolic variables across all possible input permutations |
| **State Space Coverage** | Traverses a tiny fraction ($<0.001\%$) of reachable states | Exhaustively proves properties over **100%** of reachable states |
| **Bug Detection** | Highly dependent on test sequence heuristics | Mathematically guaranteed to find the shortest counterexample (CEX) |
| **Property Specification** | Scoreboards, procedural assertions, log monitors | Mathematical Linear Temporal Logic (LTL) & SystemVerilog Assertions (SVA) |
| **Execution Engine** | Event-driven logic simulators (Icarus, VCS, ModelSim) | SMT / SAT Solvers (Z3, Boolector, Yosys, SymbiYosys) |

---

## 2. Formal Proof Engines

### A. Bounded Model Checking (BMC)
BMC unrolls the RTL transition relation $T(S_k, I_k, S_{k+1})$ for $k = 0 \dots K$:

$$\Phi_{\text{BMC}}(K) = I(S_0) \land \bigwedge_{k=0}^{K-1} T(S_k, I_k, S_{k+1}) \land \bigwedge_{k=0}^{K} A(I_k) \land \bigvee_{k=0}^{K} \neg P(S_k)$$

- If $\Phi_{\text{BMC}}(K)$ is **SAT**, the solver returns a concrete counterexample trace of length $\le K$.
- If $\Phi_{\text{BMC}}(K)$ is **UNSAT**, no reachable state within depth $K$ violates property $P$.

### B. $k$-Induction (Unbounded Proof)
To establish an unbounded proof holding for all infinite time horizons:
1. **Base Step**: Prove property holds for the first $k$ steps from initial state $I(S_0)$.
2. **Inductive Step**: Assume property holds for an arbitrary contiguous sequence of $k$ reachable states $S_m \dots S_{m+k-1}$, and prove it must hold for $S_{m+k}$.

---

## 3. FORMAL-Guard Dual-Engine Architecture
FORMAL-Guard integrates:
1. **Native SymbiYosys / Yosys Flow**: Industry-standard open-source formal toolchain invoking SMT solvers (Z3, Boolector).
2. **Direct Z3 SMT Prover**: A zero-dependency mathematical formal model unrolling the bit-level transition relations and refutation queries, exporting `.vcd` counterexample traces automatically.
