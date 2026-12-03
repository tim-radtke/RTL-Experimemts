`timescale 1ns/1ps
// P6: pipelined int8 dot product + ReLU + requantize (a tiny neural-net neuron)
// Spec: see README.md in this folder.
//   - accepts a new (a, b) pair every cycle (full throughput)
//   - constant latency, at most 6 cycles from in_valid to out_valid
//   - out_acc is the exact sum of N signed int8 x int8 products
//   - out_q = clamp( (out_acc + 2**(SHIFT-1)) >>> SHIFT, 0, 127 ), and 0 if out_acc <= 0
module dot_product #(
    parameter int N     = 8,                     // lanes, power of 2
    parameter int SHIFT = 6,                     // requantization right-shift
    parameter int ACC_W = 16 + $clog2(N)         // enough bits that the sum never overflows
) (
    input  logic                    clk,
    input  logic                    rst,         // synchronous, active-high
    input  logic                    in_valid,
    input  logic [N*8-1:0]          a,           // lane i = a[8*i +: 8], signed int8
    input  logic [N*8-1:0]          b,
    output logic                    out_valid,
    output logic signed [ACC_W-1:0] out_acc,
    output logic [7:0]              out_q        // 0..127
);
    // TODO: multiply stage, registered adder tree, requantize stage,
    //       and a valid shift register that matches the data latency

    assign out_valid = 1'b0;   // TODO
    assign out_acc   = '0;     // TODO
    assign out_q     = '0;     // TODO
endmodule
