`timescale 1ns/1ps
// P5: order lifecycle state machine with a risk check   (TIMED: 2 hours)
// Spec: see README.md in this folder. Read the whole spec and the testbench first.
//
// All outputs are registered. Pulses are high for exactly one cycle.
// State encoding is fixed so the testbench can check it:
//   0 = IDLE, 1 = PENDING (sent, waiting for ack), 2 = LIVE (resting), 3 = CXL_PENDING
module order_fsm #(
    parameter int MAX_POS     = 100,     // |position| limit, inclusive
    parameter int ACK_TIMEOUT = 8        // cycles to wait for an ack before cancelling
) (
    input  logic               clk,
    input  logic               rst,          // synchronous, active-high

    // from the strategy
    input  logic               sig_valid,
    input  logic               sig_side,     // 1 = buy, 0 = sell
    input  logic [15:0]        sig_qty,
    input  logic [31:0]        sig_price,
    input  logic               cancel_req,

    // from the exchange
    input  logic               ack_valid,
    input  logic               ack_accept,   // 1 = accepted, 0 = rejected
    input  logic               fill_valid,
    input  logic [15:0]        fill_qty,     // never exceeds the remaining quantity
    input  logic               cxl_ack_valid,

    // to the exchange
    output logic               ord_valid,    // pulse
    output logic               ord_side,
    output logic [15:0]        ord_qty,
    output logic [31:0]        ord_price,
    output logic               cxl_valid,    // pulse

    // status
    output logic               risk_reject,  // pulse: signal refused by the position limit
    output logic               ord_rejected, // pulse: exchange rejected the order
    output logic [1:0]         state,
    output logic signed [31:0] position,     // net filled position, buys positive
    output logic [15:0]        remaining     // unfilled quantity of the working order, 0 in IDLE
);
    // TODO

    always_ff @(posedge clk) begin
        if (rst) begin
            ord_valid <= 1'b0; ord_side <= 1'b0; ord_qty <= '0; ord_price <= '0;
            cxl_valid <= 1'b0; risk_reject <= 1'b0; ord_rejected <= 1'b0;
            state <= 2'd0; position <= '0; remaining <= '0;
        end else begin
            // TODO
        end
    end
endmodule
