`timescale 1ns/1ps
// Self-checking testbench for P6 dot_product.
// Checks values against a software model, a constant latency <= 6, and
// one-result-per-cycle throughput (including back-to-back and gapped inputs).
module tb_dot_product;
    localparam int N = 8, SHIFT = 6, ACC_W = 16 + $clog2(N), MAX_LAT = 6;

    logic clk = 0, rst = 1, in_valid = 0;
    logic [N*8-1:0] a = '0, b = '0;
    logic out_valid;
    logic signed [ACC_W-1:0] out_acc;
    logic [7:0] out_q;

    dot_product #(.N(N), .SHIFT(SHIFT)) dut (.*);
    always #5 clk = ~clk;

    int errors = 0, cycle = 0;
    task automatic fail(input string msg);
        errors++;
        if (errors <= 10) $display("cycle %0d ERROR: %s", cycle, msg);
    endtask

    // expected results with the cycle they went in
    int exp_acc [8192];
    int exp_q   [8192];
    int exp_cyc [8192];
    int q_wr = 0, q_rd = 0, latency = -1, outputs = 0;

    function automatic int model_acc(logic [N*8-1:0] x, logic [N*8-1:0] y);
        int s = 0;
        for (int i = 0; i < N; i++) s += $signed(x[8*i +: 8]) * $signed(y[8*i +: 8]);
        return s;
    endfunction
    function automatic int model_q(int acc);
        int r;
        if (acc <= 0) return 0;
        r = (acc + (1 << (SHIFT - 1))) >>> SHIFT;
        return (r > 127) ? 127 : r;
    endfunction

    always @(posedge clk) if (!rst) begin
        cycle++;
        if (in_valid) begin
            exp_acc[q_wr % 8192] = model_acc(a, b);
            exp_q[q_wr % 8192]   = model_q(model_acc(a, b));
            exp_cyc[q_wr % 8192] = cycle;
            q_wr++;
        end
        if (out_valid) begin
            outputs++;
            if (q_rd >= q_wr) fail("out_valid with no input outstanding");
            else begin
                int lat;
                lat = cycle - exp_cyc[q_rd % 8192];
                if (latency < 0) begin
                    latency = lat;
                    $display("measured latency: %0d cycles", latency);
                    if (latency > MAX_LAT) fail($sformatf("latency %0d exceeds %0d", latency, MAX_LAT));
                end else if (lat != latency) fail($sformatf("latency changed: %0d, first was %0d", lat, latency));
                if (out_acc !== exp_acc[q_rd % 8192][ACC_W-1:0])
                    fail($sformatf("out_acc=%0d expected %0d", out_acc, exp_acc[q_rd % 8192]));
                if (out_q !== exp_q[q_rd % 8192][7:0])
                    fail($sformatf("out_q=%0d expected %0d (acc %0d)", out_q, exp_q[q_rd % 8192], exp_acc[q_rd % 8192]));
                q_rd++;
            end
        end
        if (q_wr - q_rd > MAX_LAT + 1) fail("inputs are not coming out: throughput or valid pipeline broken");
    end

    task automatic drive(bit v, logic [N*8-1:0] x, logic [N*8-1:0] y);
        @(negedge clk); in_valid = v; a = x; b = y;
    endtask
    function automatic logic [N*8-1:0] fill_lanes(logic [7:0] v);
        logic [N*8-1:0] r;
        for (int i = 0; i < N; i++) r[8*i +: 8] = v;
        return r;
    endfunction
    function automatic logic [N*8-1:0] rand_lanes();
        logic [N*8-1:0] r;
        for (int i = 0; i < N; i++) r[8*i +: 8] = $urandom;
        return r;
    endfunction

    initial begin
        $dumpfile("p6.vcd"); $dumpvars(0, tb_dot_product);
        repeat (3) @(negedge clk);
        rst = 0;
        $display("phase 1: corner values");
        drive(1, fill_lanes(8'h80), fill_lanes(8'h80));   // -128 * -128 * 8 = +131072 (max)
        drive(1, fill_lanes(8'h80), fill_lanes(8'h7F));   // -128 * 127 * 8 (most negative)
        drive(1, fill_lanes(8'h7F), fill_lanes(8'h7F));
        drive(1, fill_lanes(8'h01), fill_lanes(8'h20));   // 8*32 = 256 -> 4 exactly
        drive(1, fill_lanes(8'h01), fill_lanes(8'h04));   // 32 -> 0.5 rounds up to 1
        drive(1, fill_lanes(8'h01), fill_lanes(8'h03));   // 24 -> 0.375 rounds to 0
        drive(1, fill_lanes(8'h00), fill_lanes(8'h00));
        drive(0, '0, '0);
        repeat (10) drive(0, '0, '0);
        $display("phase 2: back-to-back random (full throughput)");
        repeat (3000) drive(1, rand_lanes(), rand_lanes());
        $display("phase 3: random with gaps");
        repeat (3000) drive(($urandom % 3) != 0, rand_lanes(), rand_lanes());
        repeat (MAX_LAT + 4) drive(0, '0, '0);
        if (q_rd != q_wr) fail($sformatf("%0d inputs never produced an output", q_wr - q_rd));
        if (outputs == 0) fail("no outputs at all");
        $display("%0d results checked", q_rd);
        if (errors == 0) $display("*** P6 PASS ***");
        else             $display("*** P6 FAIL: %0d errors ***", errors);
        $finish;
    end
endmodule
