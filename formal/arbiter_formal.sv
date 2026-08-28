// =============================================================================
// File: arbiter_formal.sv
// Project: FORMAL-Guard (Exhaustive RTL Property Verification Framework)
// Description: Top-level Formal Verification Harness with Assumptions & Binding
// =============================================================================

`timescale 1ns/1ps

module arbiter_formal (
    input logic       clk,
    input logic       rst_n,
    input logic [3:0] req
);

    logic [3:0] grant;
    logic [1:0] priority_ptr;

`ifdef BUGGY_DUT
    rr_arbiter_buggy dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .req         (req),
        .grant       (grant),
        .priority_ptr(priority_ptr)
    );
`else
    rr_arbiter dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .req         (req),
        .grant       (grant),
        .priority_ptr(priority_ptr)
    );
`endif

    // -------------------------------------------------------------------------
    // FORMAL ASSUMPTIONS
    // -------------------------------------------------------------------------
    // Standard synchronous reset sequence for initial formal state exploration
    logic [2:0] reset_cycles = 0;
    always_ff @(posedge clk) begin
        if (reset_cycles < 3'd4)
            reset_cycles <= reset_cycles + 1'b1;
    end

    // Hold reset low for the first 2 cycles, then release
    assume_init_reset: assume property (@(posedge clk) (reset_cycles < 3'd2) |-> (!rst_n));
    assume_deassert_reset: assume property (@(posedge clk) (reset_cycles >= 3'd2) |-> (rst_n));

    // -------------------------------------------------------------------------
    // INSTANTIATE FORMAL PROPERTIES
    // -------------------------------------------------------------------------
    arbiter_properties u_safety (
        .clk         (clk),
        .rst_n       (rst_n),
        .req         (req),
        .grant       (grant),
        .priority_ptr(priority_ptr)
    );

    arbiter_fairness u_fairness (
        .clk         (clk),
        .rst_n       (rst_n),
        .req         (req),
        .grant       (grant)
    );

endmodule
