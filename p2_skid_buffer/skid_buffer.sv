`timescale 1ns/1ps
// P2: skid buffer (registered valid/ready pipeline stage)
// Spec: see README.md in this folder.
//   - every output (s_ready, m_valid, m_data) comes straight from a flop
//   - full throughput: one transfer per cycle when m_ready stays high
//   - no loss, no duplication, order preserved
module skid_buffer #(
    parameter int WIDTH = 32
) (
    input  logic             clk,
    input  logic             rst,       // synchronous, active-high
    // upstream (slave) side
    input  logic             s_valid,
    output logic             s_ready,
    input  logic [WIDTH-1:0] s_data,
    // downstream (master) side
    output logic             m_valid,
    input  logic             m_ready,
    output logic [WIDTH-1:0] m_data
);
    // TODO

    assign s_ready = 1'b0;   // TODO: must be driven by a flop
    assign m_valid = 1'b0;   // TODO
    assign m_data  = '0;     // TODO
endmodule
