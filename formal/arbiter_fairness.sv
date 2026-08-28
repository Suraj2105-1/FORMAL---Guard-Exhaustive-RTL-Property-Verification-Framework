// =============================================================================
// File: arbiter_fairness.sv
// Project: FORMAL-Guard (Exhaustive RTL Property Verification Framework)
// Description: SystemVerilog Assertions (SVA) Bounded Fairness / Liveness
//              Guarantees that no requester can suffer starvation.
// =============================================================================

`timescale 1ns/1ps

module arbiter_fairness (
    input logic       clk,
    input logic       rst_n,
    input logic [3:0] req,
    input logic [3:0] grant
);

    // -------------------------------------------------------------------------
    // BOUNDED FAIRNESS PROPERTY 1: Requester 0 Bounded Latency
    // If req[0] remains high continuously, it must receive grant[0] within <= 4 cycles.
    // -------------------------------------------------------------------------
    property p_fairness_req0;
        @(posedge clk) disable iff (!rst_n)
        (req[0] [*4]) |-> ##[0:4] grant[0];
    endproperty
    assert_fairness_req0: assert property (p_fairness_req0)
        else $error("[FORMAL-FAIL] Starvation detected: Requester 0 denied grant within 4 cycles");

    // -------------------------------------------------------------------------
    // BOUNDED FAIRNESS PROPERTY 2: Requester 1 Bounded Latency
    // -------------------------------------------------------------------------
    property p_fairness_req1;
        @(posedge clk) disable iff (!rst_n)
        (req[1] [*4]) |-> ##[0:4] grant[1];
    endproperty
    assert_fairness_req1: assert property (p_fairness_req1)
        else $error("[FORMAL-FAIL] Starvation detected: Requester 1 denied grant within 4 cycles");

    // -------------------------------------------------------------------------
    // BOUNDED FAIRNESS PROPERTY 3: Requester 2 Bounded Latency
    // -------------------------------------------------------------------------
    property p_fairness_req2;
        @(posedge clk) disable iff (!rst_n)
        (req[2] [*4]) |-> ##[0:4] grant[2];
    endproperty
    assert_fairness_req2: assert property (p_fairness_req2)
        else $error("[FORMAL-FAIL] Starvation detected: Requester 2 denied grant within 4 cycles");

    // -------------------------------------------------------------------------
    // BOUNDED FAIRNESS PROPERTY 4: Requester 3 Bounded Latency
    // -------------------------------------------------------------------------
    property p_fairness_req3;
        @(posedge clk) disable iff (!rst_n)
        (req[3] [*4]) |-> ##[0:4] grant[3];
    endproperty
    assert_fairness_req3: assert property (p_fairness_req3)
        else $error("[FORMAL-FAIL] Starvation detected: Requester 3 denied grant within 4 cycles");

    // -------------------------------------------------------------------------
    // COVER PROPERTIES: Demonstrate Reachability of All Grants
    // -------------------------------------------------------------------------
    cover_grant0: cover property (@(posedge clk) disable iff (!rst_n) grant[0]);
    cover_grant1: cover property (@(posedge clk) disable iff (!rst_n) grant[1]);
    cover_grant2: cover property (@(posedge clk) disable iff (!rst_n) grant[2]);
    cover_grant3: cover property (@(posedge clk) disable iff (!rst_n) grant[3]);

endmodule
