`timescale 1ns/1ps
// P4: MoldUDP64 + Nasdaq ITCH 5.0 parser, one byte per cycle
// Spec: see README.md in this folder (byte layouts are there).
//
// Input: the UDP payload of one MoldUDP64 packet per in_last-terminated burst:
//   [20-byte MoldUDP64 header][2-byte len][msg] [2-byte len][msg] ...
// in_valid may drop for any number of cycles in the middle of a packet.
//
// Output: a 1-cycle pulse per decoded message, any fixed or variable latency.
// Only 'A' (Add Order), 'D' (Order Delete) and 'E' (Order Executed) are decoded;
// every other type must be skipped using its length prefix.
module itch_parser (
    input  logic        clk,
    input  logic        rst,             // synchronous, active-high
    input  logic        in_valid,
    input  logic [7:0]  in_data,
    input  logic        in_last,         // last byte of the UDP payload

    // 'A' Add Order
    output logic        add_valid,
    output logic [63:0] add_order_ref,
    output logic        add_side,        // 1 = buy ('B'), 0 = sell ('S')
    output logic [31:0] add_shares,
    output logic [63:0] add_stock,       // 8 ASCII chars, first char in [63:56]
    output logic [31:0] add_price,       // 4 implied decimal places
    // 'D' Order Delete
    output logic        del_valid,
    output logic [63:0] del_order_ref,
    // 'E' Order Executed
    output logic        exe_valid,
    output logic [63:0] exe_order_ref,
    output logic [31:0] exe_shares,
    // MoldUDP64 sequence gap: header sequence number != previous seq + previous count
    // (no check on the very first packet after reset)
    output logic        gap_valid,
    output logic [63:0] gap_expected,
    output logic [63:0] gap_received
);
    // TODO: header byte counter, sequence tracking, length capture,
    //       message byte counter, field capture by byte offset, output pulses

    assign add_valid = 1'b0;  assign add_order_ref = '0; assign add_side = 1'b0;
    assign add_shares = '0;   assign add_stock = '0;     assign add_price = '0;
    assign del_valid = 1'b0;  assign del_order_ref = '0;
    assign exe_valid = 1'b0;  assign exe_order_ref = '0; assign exe_shares = '0;
    assign gap_valid = 1'b0;  assign gap_expected = '0;  assign gap_received = '0;
endmodule
