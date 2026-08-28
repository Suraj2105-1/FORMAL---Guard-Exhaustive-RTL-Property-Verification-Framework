// =============================================================================
// File: arbiter_pkg.sv
// Project: FORMAL-Guard (Exhaustive RTL Property Verification Framework)
// Description: Package definitions for 4-requestor Round-Robin Bus Arbiter
// =============================================================================

`timescale 1ns/1ps

package arbiter_pkg;

    localparam int NUM_REQS = 4;
    localparam int PTR_WIDTH = $clog2(NUM_REQS); // 2 bits for 4 requesters

    typedef logic [NUM_REQS-1:0]  req_vec_t;
    typedef logic [NUM_REQS-1:0]  grant_vec_t;
    typedef logic [PTR_WIDTH-1:0] ptr_t;

    typedef enum logic [1:0] {
        STATE_IDLE       = 2'b00,
        STATE_ARBITRATE  = 2'b01,
        STATE_GRANT      = 2'b10
    } arb_state_e;

endpackage : arbiter_pkg
