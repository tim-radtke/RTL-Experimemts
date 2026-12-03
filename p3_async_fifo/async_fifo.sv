`timescale 1ns/1ps
// P3: asynchronous (dual-clock) FIFO
// Spec: see README.md in this folder.
//   - Gray-coded pointers, each synchronized into the other domain with 2 flops
//   - wfull computed in the write domain, rempty in the read domain
//   - writes while wfull and reads while rempty are ignored
//   - show-ahead read: rdata is valid whenever rempty is low
module async_fifo #(
    parameter int WIDTH  = 8,
    parameter int ADDR_W = 4                 // depth = 2**ADDR_W
) (
    // write domain
    input  logic             wclk,
    input  logic             wrst,           // synchronous to wclk, active-high
    input  logic             winc,
    input  logic [WIDTH-1:0] wdata,
    output logic             wfull,
    // read domain
    input  logic             rclk,
    input  logic             rrst,           // synchronous to rclk, active-high
    input  logic             rinc,
    output logic [WIDTH-1:0] rdata,
    output logic             rempty
);
    // TODO: storage, binary + Gray pointers in each domain,
    //       2-flop synchronizers for the Gray pointers, full/empty generation

    assign wfull  = 1'b1;   // TODO
    assign rempty = 1'b1;   // TODO
    assign rdata  = '0;     // TODO
endmodule
