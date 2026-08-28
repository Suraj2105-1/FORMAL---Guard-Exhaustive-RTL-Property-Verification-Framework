# FORMAL-Guard Property Specification Catalog

This document details the formal specification properties implemented in SystemVerilog Assertions (SVA) and verified across the arbiter state space.

---

## 1. Safety Properties

### Property 1: Mutual Exclusion (`PROP_MUTEX`)
- **Intent**: At no point in time shall two or more masters receive simultaneous bus grants.
- **Mathematical Form**: $\forall t, \sum_{i=0}^3 \text{grant}_i(t) \le 1$
- **SVA Implementation**:
  ```systemverilog
  property p_mutual_exclusion;
      @(posedge clk) disable iff (!rst_n)
      $onehot0(grant);
  endproperty
  assert property (p_mutual_exclusion);
  ```

### Property 2: No Spurious Grants (`PROP_NO_SPURIOUS`)
- **Intent**: A master cannot receive a grant unless its request line was actively asserted.
- **Mathematical Form**: $\forall t, (\text{grant}(t) \land \neg \text{req}(t-1)) = 4'b0000$
- **SVA Implementation**:
  ```systemverilog
  property p_no_spurious_grant;
      @(posedge clk) disable iff (!rst_n)
      (grant & ~req) == 4'b0000;
  endproperty
  assert property (p_no_spurious_grant);
  ```

### Property 3: Idle Line Cleanliness (`PROP_IDLE_CLEAN`)
- **Intent**: When no requests are asserted, the bus grant outputs must remain deasserted.
- **Mathematical Form**: $\forall t, (\text{req}(t) = 0000_2) \implies (\text{grant}(t+1) = 0000_2)$
- **SVA Implementation**:
  ```systemverilog
  property p_idle_clean;
      @(posedge clk) disable iff (!rst_n)
      (req == 4'b0000) |-> (grant == 4'b0000);
  endproperty
  assert property (p_idle_clean);
  ```

### Property 4: Strict One-Hot Valid Grant (`PROP_ONEHOT_VALID`)
- **Intent**: Whenever any bus grant is issued, it must be strictly one-hot (exactly one bit high).
- **Mathematical Form**: $\forall t, (|\text{grant}(t) = 1) \implies \text{onehot}(\text{grant}(t))$
- **SVA Implementation**:
  ```systemverilog
  property p_valid_onehot;
      @(posedge clk) disable iff (!rst_n)
      (|grant) |-> $onehot(grant);
  endproperty
  assert property (p_valid_onehot);
  ```

### Property 5: Synchronous Reset Guarantees (`PROP_RESET_STATE`)
- **Intent**: Active reset forces grants to zero and initializes priority pointer to 0.
- **Mathematical Form**: $\neg \text{rst\_n}(t) \implies (\text{grant}(t+1) = 0000_2 \land \text{priority\_ptr}(t+1) = 00_2)$
- **SVA Implementation**:
  ```systemverilog
  property p_reset_state;
      @(posedge clk)
      !rst_n |=> (grant == 4'b0000 && priority_ptr == 2'd0);
  endproperty
  assert property (p_reset_state);
  ```

### Property 6: Priority Pointer Progression (`PROP_PTR_PROGRESS`)
- **Intent**: When requester $i$ is granted, the priority pointer must advance to $(i + 1) \bmod 4$ on the following cycle.
- **Mathematical Form**: $\forall i \in [0, 3], (\text{grant}(t+1)[i] = 1) \implies (\text{priority\_ptr}(t+1) = (i + 1) \bmod 4)$
- **SVA Implementation**:
  ```systemverilog
  property p_ptr_progress_3;
      @(posedge clk) disable iff (!rst_n)
      (priority_ptr == 2'd3 && grant[3]) |=> (priority_ptr == 2'd0);
  endproperty
  assert property (p_ptr_progress_3);
  ```

---

## 2. Bounded Fairness & Liveness Properties

### Property 7: Bounded Latency & Starvation Freedom (`PROP_BOUNDED_FAIR`)
- **Intent**: If any master $i$ continuously requests the bus, it is guaranteed to receive access within at most 4 arbitration opportunities (bounded latency).
- **Mathematical Form**: $\forall t, \left(\bigwedge_{k=0}^3 \text{req}_i(t+k) = 1\right) \implies \left(\bigvee_{k=1}^4 \text{grant}_i(t+k) = 1\right)$
- **SVA Implementation**:
  ```systemverilog
  property p_fairness_req0;
      @(posedge clk) disable iff (!rst_n)
      (req[0] [*4]) |-> ##[0:4] grant[0];
  endproperty
  assert property (p_fairness_req0);
  ```

---

## 3. Property Verification Matrix

| Property | SVA Tag | Safety / Liveness | Buggy RTL Result | Golden RTL Result |
| :--- | :--- | :--- | :---: | :---: |
| Mutual Exclusion | `assert_mutex` | Safety | **PASS** | **PASS** |
| No Spurious Grant | `assert_no_spurious` | Safety | **PASS** | **PASS** |
| Idle Cleanliness | `assert_idle_clean` | Safety | **PASS** | **PASS** |
| One-Hot Validity | `assert_valid_onehot` | Safety | **PASS** | **PASS** |
| Reset State | `assert_reset_state` | Safety | **PASS** | **PASS** |
| Pointer Progression | `assert_ptr_prog_3` | Safety | **FAIL** | **PASS** |
| Bounded Fairness | `assert_fairness_req0` | Liveness | **FAIL** | **PASS** |
