// =============================================================================
// File: rr_arbiter_buggy.sv
// Project: FORMAL-Guard (Exhaustive RTL Property Verification Framework)
// Description: Intentional Buggy 4-Requestor Round-Robin Bus Arbiter
//              BUG INJECTED: Pointer wrap-around failure on serving requester 3.
//              Instead of wrapping pointer to 0, pointer remains stuck at 3.
//              This causes persistent starvation of Requester 0 under simultaneous load,
//              which passes directed non-overlapping tests but fails formal fairness!
// =============================================================================

`timescale 1ns/1ps

module rr_arbiter_buggy (
    input  logic        clk,
    input  logic        rst_n,      // Active-low synchronous reset
    input  logic [3:0]  req,        // 4 independent request inputs
    output logic [3:0]  grant,      // 4 mutually exclusive grant outputs
    output logic [1:0]  priority_ptr// Current base priority pointer
);

    logic [3:0] next_grant;
    logic [1:0] next_ptr;
    logic       grant_active;

    // Combinational Priority Arbiter Logic with Injected Wrap-Around Bug
    always_comb begin
        next_grant   = 4'b0000;
        next_ptr     = priority_ptr;
        grant_active = 1'b0;

        case (priority_ptr)
            2'd0: begin
                if      (req[0]) begin next_grant = 4'b0001; next_ptr = 2'd1; grant_active = 1'b1; end
                else if (req[1]) begin next_grant = 4'b0010; next_ptr = 2'd2; grant_active = 1'b1; end
                else if (req[2]) begin next_grant = 4'b0100; next_ptr = 2'd3; grant_active = 1'b1; end
                else if (req[3]) begin next_grant = 4'b1000; next_ptr = 2'd0; grant_active = 1'b1; end
            end

            2'd1: begin
                if      (req[1]) begin next_grant = 4'b0010; next_ptr = 2'd2; grant_active = 1'b1; end
                else if (req[2]) begin next_grant = 4'b0100; next_ptr = 2'd3; grant_active = 1'b1; end
                else if (req[3]) begin next_grant = 4'b1000; next_ptr = 2'd0; grant_active = 1'b1; end
                else if (req[0]) begin next_grant = 4'b0001; next_ptr = 2'd1; grant_active = 1'b1; end
            end

            2'd2: begin
                if      (req[2]) begin next_grant = 4'b0100; next_ptr = 2'd3; grant_active = 1'b1; end
                else if (req[3]) begin next_grant = 4'b1000; next_ptr = 2'd0; grant_active = 1'b1; end
                else if (req[0]) begin next_grant = 4'b0001; next_ptr = 2'd1; grant_active = 1'b1; end
                else if (req[1]) begin next_grant = 4'b0010; next_ptr = 2'd2; grant_active = 1'b1; end
            end

            2'd3: begin
                // INTENTIONAL SUBTLE BUG:
                // When granting requester 3 at ptr=3, correctly it should wrap next_ptr = 2'd0.
                // BUG: next_ptr is erroneously kept at 2'd3!
                if      (req[3]) begin next_grant = 4'b1000; next_ptr = 2'd3; grant_active = 1'b1; end // BUG!
                else if (req[0]) begin next_grant = 4'b0001; next_ptr = 2'd1; grant_active = 1'b1; end
                else if (req[1]) begin next_grant = 4'b0010; next_ptr = 2'd2; grant_active = 1'b1; end
                else if (req[2]) begin next_grant = 4'b0100; next_ptr = 2'd3; grant_active = 1'b1; end
            end

            default: begin
                next_grant   = 4'b0000;
                next_ptr     = 2'd0;
                grant_active = 1'b0;
            end
        endcase
    end

    // Sequential State Update
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            grant        <= 4'b0000;
            priority_ptr <= 2'd0;
        end else begin
            grant        <= next_grant;
            if (grant_active) begin
                priority_ptr <= next_ptr;
            end
        end
    end

endmodule
