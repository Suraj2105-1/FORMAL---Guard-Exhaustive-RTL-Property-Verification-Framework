# Architecture Specification: 4-Requestor Round-Robin Bus Arbiter

## 1. Overview
The **FORMAL-Guard** bus arbiter is a synthesizable SystemVerilog module designed to arbitrate shared bus access among 4 independent, concurrent master requestors (`req[3:0]`). It provides single-cycle arbitration with fair, starvation-free round-robin priority rotation.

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
```

---

## 2. Interface Definition

| Port Name | Direction | Width | Description |
| :--- | :--- | :--- | :--- |
| `clk` | Input | 1 | Positive-edge system clock |
| `rst_n` | Input | 1 | Active-low synchronous reset |
| `req` | Input | 4 | Active-high request lines from agents 0, 1, 2, and 3 |
| `grant` | Output | 4 | Mutually exclusive active-high grant lines to agents 0..3 |
| `priority_ptr` | Output | 2 | Current base priority pointer ($0 \le \text{ptr} \le 3$) |

---

## 3. Priority Search Mechanism
The arbiter maintains an internal registered 2-bit pointer (`priority_ptr`). During any arbitration cycle, candidate requestors are evaluated in cyclical ascending order starting from `priority_ptr`:

$$\text{Search Order}(\text{ptr}) = \Big[ \text{ptr},\ (\text{ptr} + 1) \bmod 4,\ (\text{ptr} + 2) \bmod 4,\ (\text{ptr} + 3) \bmod 4 \Big]$$

### Priority Evaluation Matrix

| Current `priority_ptr` | Highest Priority (0) | Second Priority (1) | Third Priority (2) | Lowest Priority (3) |
| :---: | :---: | :---: | :---: | :---: |
| **`2'd0`** | `req[0]` | `req[1]` | `req[2]` | `req[3]` |
| **`2'd1`** | `req[1]` | `req[2]` | `req[3]` | `req[0]` |
| **`2'd2`** | `req[2]` | `req[3]` | `req[0]` | `req[1]` |
| **`2'd3`** | `req[3]` | `req[0]` | `req[1]` | `req[2]` |

---

## 4. State Update and Dynamic Priority Rotation
1. **Grant Selection**: The first active request in the search order receives a grant (`grant[i] = 1`). All other grant lines remain `0`.
2. **Pointer Advancement**:
   - If agent $i$ is granted, on the next clock edge:
     $$\text{priority\_ptr} \leftarrow (i + 1) \bmod 4$$
   - If no requests are active (`req == 4'b0000`), `grant <= 4'b0000` and `priority_ptr` retains its current value.
3. **Reset State**: When `rst_n == 0`, `grant <= 4'b0000` and `priority_ptr <= 2'd0`.

---

## 5. Microarchitecture Datapath
```
           req[3:0]
              │
              ├────────► [ Priority Rotator / Barrel Shifter ]
              │                     ▲
              │                     │ priority_ptr[1:0]
              │          [ Shifted Request Vector ]
              │                     │
              │                     ▼
              │          [ 4-bit Priority Encoder ]
              │                     │
              │          [ Shifted Grant Vector ]
              │                     │
              │                     ▼
              │          [ Un-shifter & Grant Mask ]
              │                     │
              ├─────────────────────┼─────────► grant[3:0] (Registered)
              │                     ▼
              └────────► [ Pointer Update Logic ] ──► priority_ptr[1:0] (Registered)
```
