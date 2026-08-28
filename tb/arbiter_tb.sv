// =============================================================================
// File: arbiter_tb.sv
// Project: FORMAL-Guard (Exhaustive RTL Property Verification Framework)
// Description: Directed Simulation Testbench for Round-Robin Bus Arbiter
//              Runs 32 directed test scenarios covering single-request,
//              alternating requests, burst requests, and idle cycles.
// =============================================================================

`timescale 1ns/1ps

module arbiter_tb;

    logic        clk;
    logic        rst_n;
    logic [3:0]  req;
    logic [3:0]  grant;
    logic [1:0]  priority_ptr;

    int test_count = 0;
    int pass_count = 0;
    int fail_count = 0;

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

    task check_grant(input [3:0] expected_grant, input string test_name);
        test_count++;
        @(posedge clk);
        #1; // Sample after register update
        if (grant === expected_grant) begin
            pass_count++;
            $display("[PASS] Test %02d: %s | req=%b -> grant=%b, ptr=%0d", 
                     test_count, test_name, req, grant, priority_ptr);
        end else begin
            fail_count++;
            $display("[FAIL] Test %02d: %s | req=%b -> grant=%b (Expected: %b), ptr=%0d", 
                     test_count, test_name, req, grant, expected_grant, priority_ptr);
        end
    endtask

    initial begin
        $dumpfile("waveforms/arbiter_sim.vcd");
        $dumpvars(0, arbiter_tb);

        clk   = 0;
        rst_n = 0;
        req   = 4'b0000;

        // Reset Sequence
        repeat (3) @(posedge clk);
        rst_n = 1;
        @(posedge clk);

        $display("============================================================");
        $display(" FORMAL-GUARD: DIRECTED SIMULATION TESTBENCH (32 TESTS)");
        $display("============================================================");

        // Group 1: Idle and Single-Agent Requests (Tests 1-8)
        req = 4'b0000; check_grant(4'b0000, "Idle line check 1");
        req = 4'b0001; check_grant(4'b0001, "Single Req 0");
        req = 4'b0000; check_grant(4'b0000, "Idle line check 2");
        req = 4'b0010; check_grant(4'b0010, "Single Req 1");
        req = 4'b0000; check_grant(4'b0000, "Idle line check 3");
        req = 4'b0100; check_grant(4'b0100, "Single Req 2");
        req = 4'b0000; check_grant(4'b0000, "Idle line check 4");
        req = 4'b1000; check_grant(4'b1000, "Single Req 3");

        // Group 2: Two-Agent Contention & Priority Alternation (Tests 9-16)
        req = 4'b0000; check_grant(4'b0000, "Idle line check 5");
        req = 4'b0011; check_grant(4'b0001, "Req 0 & 1 (Req 0 served)");
        req = 4'b0010; check_grant(4'b0010, "Req 1 continues (Req 1 served)");
        req = 4'b0000; check_grant(4'b0000, "Idle line check 6");
        req = 4'b0110; check_grant(4'b0100, "Req 1 & 2 (Req 2 served)");
        req = 4'b0100; check_grant(4'b0100, "Req 2 continues (Req 2 served)");
        req = 4'b0000; check_grant(4'b0000, "Idle line check 7");
        req = 4'b1100; check_grant(4'b1000, "Req 2 & 3 (Req 3 served)");

        // Group 3: Bursts & Handshake Release (Tests 17-24)
        req = 4'b0001; check_grant(4'b0001, "Req 0 Burst 1");
        req = 4'b0001; check_grant(4'b0001, "Req 0 Burst 2");
        req = 4'b0010; check_grant(4'b0010, "Req 1 Burst");
        req = 4'b0100; check_grant(4'b0100, "Req 2 Burst");
        req = 4'b1000; check_grant(4'b1000, "Req 3 Burst");
        req = 4'b0000; check_grant(4'b0000, "Inter-burst Idle");
        req = 4'b0011; check_grant(4'b0001, "Req 0 & 1 Contention");
        req = 4'b0000; check_grant(4'b0000, "Idle Flush");

        // Group 4: Walking Priority & Reset Resumption (Tests 25-32)
        req = 4'b0001; check_grant(4'b0001, "Walk Step 0: Req 0");
        req = 4'b0010; check_grant(4'b0010, "Walk Step 1: Req 1");
        req = 4'b0100; check_grant(4'b0100, "Walk Step 2: Req 2");
        req = 4'b1000; check_grant(4'b1000, "Walk Step 3: Req 3");
        req = 4'b0000; check_grant(4'b0000, "Walk Idle Drain");
        req = 4'b0110; check_grant(4'b0010, "Sweep Pair 1 & 2");
        req = 4'b0100; check_grant(4'b0100, "Sweep Pair 2 Drain");
        req = 4'b0000; check_grant(4'b0000, "Final Verification Idle");

        $display("------------------------------------------------------------");
        $display("DIRECTED SIMULATION RESULTS: Total=%0d | Passed=%0d | Failed=%0d", 
                 test_count, pass_count, fail_count);
        $display("============================================================");

        if (fail_count == 0) begin
            $display("[DIRECTED SIMULATION STATUS]: ALL 32 TESTS PASSED");
        end else begin
            $display("[DIRECTED SIMULATION STATUS]: FAILURES DETECTED");
        end

        $finish;
    end

endmodule
