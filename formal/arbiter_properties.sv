// =============================================================================
// File: arbiter_properties.sv
// Project: FORMAL-Guard (Exhaustive RTL Property Verification Framework)
// Description: SystemVerilog Assertions (SVA) Safety Properties for Bus Arbiter
// =============================================================================

`timescale 1ns/1ps

module arbiter_properties (
    input logic       clk,
    input logic       rst_n,
    input logic [3:0] req,
    input logic [3:0] grant,
    input logic [1:0] priority_ptr
);

    // -------------------------------------------------------------------------
    // PROPERTY 1: Mutual Exclusion
    // Guarantee: At no time shall more than one requester receive a grant.
    // -------------------------------------------------------------------------
    property p_mutual_exclusion;
        @(posedge clk) disable iff (!rst_n)
        $onehot0(grant);
    endproperty
    assert_mutex: assert property (p_mutual_exclusion)
        else $error("[FORMAL-FAIL] Mutual exclusion violated: grant=%b", grant);

    // -------------------------------------------------------------------------
    // PROPERTY 2: No Grant Without Request
    // Guarantee: An unasserted request line must never receive a grant.
    // -------------------------------------------------------------------------
    property p_no_spurious_grant;
        @(posedge clk) disable iff (!rst_n)
        (grant & ~req) == 4'b0000;
    endproperty
    assert_no_spurious: assert property (p_no_spurious_grant)
        else $error("[FORMAL-FAIL] Spurious grant detected: req=%b, grant=%b", req, grant);

    // -------------------------------------------------------------------------
    // PROPERTY 3: Idle Line Cleanliness
    // Guarantee: When all requests are 0, grant must be exactly 0.
    // -------------------------------------------------------------------------
    property p_idle_clean;
        @(posedge clk) disable iff (!rst_n)
        (req == 4'b0000) |-> (grant == 4'b0000);
    endproperty
    assert_idle_clean: assert property (p_idle_clean)
        else $error("[FORMAL-FAIL] Non-zero grant during idle state: grant=%b", grant);

    // -------------------------------------------------------------------------
    // PROPERTY 4: Valid One-Hot Grant
    // Guarantee: Whenever any grant is active, it must be strictly one-hot.
    // -------------------------------------------------------------------------
    property p_valid_onehot;
        @(posedge clk) disable iff (!rst_n)
        (|grant) |-> $onehot(grant);
    endproperty
    assert_valid_onehot: assert property (p_valid_onehot)
        else $error("[FORMAL-FAIL] Multi-bit or invalid grant active: grant=%b", grant);

    // -------------------------------------------------------------------------
    // PROPERTY 5: Reset Guarantees
    // Guarantee: Reset clears all grant lines and initializes priority pointer to 0.
    // -------------------------------------------------------------------------
    property p_reset_state;
        @(posedge clk)
        !rst_n |=> (grant == 4'b0000 && priority_ptr == 2'd0);
    endproperty
    assert_reset_state: assert property (p_reset_state)
        else $error("[FORMAL-FAIL] Reset failed to clear state: grant=%b, ptr=%d", grant, priority_ptr);

    // -------------------------------------------------------------------------
    // PROPERTY 6: Round-Robin Priority Pointer Progression
    // Guarantee: Serving requester N advances starting priority pointer to (N+1)%4.
    // -------------------------------------------------------------------------
    property p_ptr_progress_0;
        @(posedge clk) disable iff (!rst_n)
        (priority_ptr == 2'd0 && grant[0]) |=> (priority_ptr == 2'd1);
    endproperty
    assert_ptr_prog_0: assert property (p_ptr_progress_0)
        else $error("[FORMAL-FAIL] Pointer failed to advance from 0 to 1");

    property p_ptr_progress_1;
        @(posedge clk) disable iff (!rst_n)
        (priority_ptr == 2'd1 && grant[1]) |=> (priority_ptr == 2'd2);
    endproperty
    assert_ptr_prog_1: assert property (p_ptr_progress_1)
        else $error("[FORMAL-FAIL] Pointer failed to advance from 1 to 2");

    property p_ptr_progress_2;
        @(posedge clk) disable iff (!rst_n)
        (priority_ptr == 2'd2 && grant[2]) |=> (priority_ptr == 2'd3);
    endproperty
    assert_ptr_prog_2: assert property (p_ptr_progress_2)
        else $error("[FORMAL-FAIL] Pointer failed to advance from 2 to 3");

    property p_ptr_progress_3;
        @(posedge clk) disable iff (!rst_n)
        (priority_ptr == 2'd3 && grant[3]) |=> (priority_ptr == 2'd0);
    endproperty
    assert_ptr_prog_3: assert property (p_ptr_progress_3)
        else $error("[FORMAL-FAIL] Pointer failed to wrap around from 3 to 0");

endmodule
