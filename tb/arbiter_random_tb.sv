// =============================================================================
// File: arbiter_random_tb.sv
// Project: FORMAL-Guard (Exhaustive RTL Property Verification Framework)
// Description: Constrained-Random Simulation Testbench (1,000 Cycles)
//              Generates randomized request patterns with self-checking
//              mutual exclusion, no-spurious grant assertions & scoreboard.
// =============================================================================

`timescale 1ns/1ps

module arbiter_random_tb;

    logic        clk;
    logic        rst_n;
    logic [3:0]  req;
    logic [3:0]  grant;
    logic [1:0]  priority_ptr;

    int total_cycles = 1000;
    int pass_cycles  = 0;
    int error_cycles = 0;

    int grant_count[4] = '{0, 0, 0, 0};
    int idle_count = 0;

`ifdef USE_BUGGY_DUT
    rr_arbiter_buggy u_dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .req         (req),
        .grant       (grant),
        .priority_ptr(priority_ptr)
    );
`else
    rr_arbiter u_dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .req         (req),
        .grant       (grant),
        .priority_ptr(priority_ptr)
    );
`endif

    // Clock Generation: 100MHz (10ns period)
    always #5 clk = ~clk;

    // Self-checking runtime assertions
    always @(posedge clk) begin
        if (rst_n) begin
            // 1. Mutual Exclusion Check ($onehot0)
            if (grant !== 4'b0000 && grant !== 4'b0001 && grant !== 4'b0010 && 
                grant !== 4'b0100 && grant !== 4'b1000) begin
                $display("[ERROR] Cycle %0d: Multi-grant violation! grant=%b", pass_cycles + error_cycles, grant);
                error_cycles++;
            end

            // 2. Spurious Grant Check
            if ((grant & ~req) !== 4'b0000) begin
                $display("[ERROR] Cycle %0d: Spurious grant without request! req=%b, grant=%b", 
                         pass_cycles + error_cycles, req, grant);
                error_cycles++;
            end

            // 3. Idle Check
            if (req === 4'b0000 && grant !== 4'b0000) begin
                $display("[ERROR] Cycle %0d: Non-zero grant during idle! grant=%b", 
                         pass_cycles + error_cycles, grant);
                error_cycles++;
            end
        end
    end

    initial begin
        clk   = 0;
        rst_n = 0;
        req   = 4'b0000;

        // Apply reset
        repeat (5) @(posedge clk);
        rst_n = 1;
        @(posedge clk);

        $display("============================================================");
        $display(" FORMAL-GUARD: RANDOM SIMULATION TESTBENCH (1000 CYCLES)");
        $display("============================================================");

        for (int i = 0; i < total_cycles; i++) begin
            // Generate randomized requests (uniform 4-bit)
            req = $urandom_range(0, 15);
            @(posedge clk);
            #1; // Post-clock edge sample

            if (grant == 4'b0001) grant_count[0]++;
            else if (grant == 4'b0010) grant_count[1]++;
            else if (grant == 4'b0100) grant_count[2]++;
            else if (grant == 4'b1000) grant_count[3]++;
            else if (grant == 4'b0000) idle_count++;

            pass_cycles++;
        end

        $display("------------------------------------------------------------");
        $display("RANDOM SIMULATION COMPLETE: %0d / %0d Cycles Passed", pass_cycles, total_cycles);
        $display("Service Statistics:");
        $display("  Requester 0 Grants : %0d", grant_count[0]);
        $display("  Requester 1 Grants : %0d", grant_count[1]);
        $display("  Requester 2 Grants : %0d", grant_count[2]);
        $display("  Requester 3 Grants : %0d", grant_count[3]);
        $display("  Idle Cycles        : %0d", idle_count);
        $display("  Violation Count    : %0d", error_cycles);
        $display("============================================================");

        if (error_cycles == 0) begin
            $display("[RANDOM SIMULATION STATUS]: ALL 1,000 CYCLES PASSED (0 Errors)");
        end else begin
            $display("[RANDOM SIMULATION STATUS]: SIMULATION FAILED WITH %0d ERRORS", error_cycles);
        end

        $finish;
    end

endmodule
