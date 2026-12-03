`timescale 1ns/1ps
// Self-checking testbench for P1 sync_fifo. Do not edit (write your own extra tests in a copy).
module tb_sync_fifo;
    localparam int WIDTH = 8;
    localparam int DEPTH = 16;
    localparam int N_RANDOM_CYCLES = 20000;

    logic clk = 0, rst = 1;
    logic wr_valid = 0, rd_ready = 0;
    logic [WIDTH-1:0] wr_data = '0;
    logic wr_ready, rd_valid;
    logic [WIDTH-1:0] rd_data;
    logic [$clog2(DEPTH):0] count;

    sync_fifo #(.WIDTH(WIDTH), .DEPTH(DEPTH)) dut (.*);

    always #5 clk = ~clk;

    // reference model: circular buffer
    logic [WIDTH-1:0] model [DEPTH];
    int m_head = 0, m_tail = 0, m_count = 0;
    int errors = 0, pushes = 0, pops = 0, cycle = 0;
    int wr_pct = 50, rd_pct = 50;

    task automatic fail(input string msg);
        errors++;
        if (errors <= 10) $display("[%0t] cycle %0d ERROR: %s", $time, cycle, msg);
    endtask

    // check outputs just before each rising edge, then update the model on the edge
    always @(posedge clk) begin
        if (!rst) begin
            cycle++;
            if (wr_ready !== (m_count < DEPTH)) fail($sformatf("wr_ready=%b but model count=%0d", wr_ready, m_count));
            if (rd_valid !== (m_count > 0))     fail($sformatf("rd_valid=%b but model count=%0d", rd_valid, m_count));
            if (count !== m_count)              fail($sformatf("count=%0d expected %0d", count, m_count));
            if (m_count > 0 && rd_data !== model[m_head])
                fail($sformatf("rd_data=%02h expected %02h (show-ahead)", rd_data, model[m_head]));
            // apply handshakes as the DUT sees them
            if (rd_valid && rd_ready && m_count > 0) begin
                m_head = (m_head + 1) % DEPTH; m_count--; pops++;
            end
            if (wr_valid && wr_ready && m_count < DEPTH) begin
                model[m_tail] = wr_data; m_tail = (m_tail + 1) % DEPTH; m_count++; pushes++;
            end
        end
    end

    // drive stimulus on the falling edge
    task automatic drive_random();
        @(negedge clk);
        wr_valid = ($urandom % 100) < wr_pct;
        wr_data  = $urandom;
        rd_ready = ($urandom % 100) < rd_pct;
    endtask

    initial begin
        $dumpfile("p1.vcd"); $dumpvars(0, tb_sync_fifo);
        repeat (3) @(negedge clk);
        rst = 0;

        // phase 1: fill completely, check full
        $display("phase 1: fill to full");
        wr_pct = 100; rd_pct = 0;
        repeat (DEPTH + 4) drive_random();
        // phase 2: drain completely
        $display("phase 2: drain to empty");
        wr_pct = 0; rd_pct = 100;
        repeat (DEPTH + 4) drive_random();
        // phase 3: simultaneous read+write at every occupancy
        $display("phase 3: streaming, both sides always active");
        wr_pct = 100; rd_pct = 100;
        repeat (200) drive_random();
        // phase 4: random mixes
        $display("phase 4: random traffic");
        for (int i = 0; i < N_RANDOM_CYCLES; i++) begin
            if (i % 2000 == 0) begin wr_pct = $urandom_range(90, 10); rd_pct = $urandom_range(90, 10); end
            drive_random();
        end
        @(negedge clk);
        if (pushes == 0) fail("no writes were ever accepted");
        $display("pushes=%0d pops=%0d", pushes, pops);
        if (errors == 0) $display("*** P1 PASS ***");
        else             $display("*** P1 FAIL: %0d errors ***", errors);
        $finish;
    end
endmodule
