`timescale 1ns/1ps
// P1: synchronous show-ahead (first-word fall-through) FIFO
// Spec: see README.md in this folder. Replace the TODOs; keep the port list as is.
module sync_fifo #(
    parameter int WIDTH = 8,
    parameter int DEPTH = 16              // must be a power of 2
) (
    input  logic                     clk,
    input  logic                     rst,      // synchronous, active-high
    // write side
    input  logic                     wr_valid,
    input  logic [WIDTH-1:0]         wr_data,
    output logic                     wr_ready, // high when not full
    // read side (show-ahead: rd_data is valid whenever rd_valid is high)
    output logic                     rd_valid, // high when not empty
    output logic [WIDTH-1:0]         rd_data,
    input  logic                     rd_ready,
    // occupancy, 0..DEPTH
    output logic [$clog2(DEPTH):0]   count
);
    // TODO: storage, read/write pointers, full/empty logic
    logic [WIDTH-1:0] fifo_arr [DEPTH];


    assign wr_ready = 1'b0;   // TODO
    assign rd_valid = 1'b0;   // TODO
    assign rd_data  = '0;     // TODO
    assign count    = '0;     // TODO
endmodule
