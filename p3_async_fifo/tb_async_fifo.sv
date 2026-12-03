`timescale 1ns/1ps
// Self-checking testbench for P3 async_fifo.
// Runs several clock ratios. Checks ordering, no loss/duplication, exact
// capacity (wfull asserts after exactly 2**ADDR_W writes), and that rempty
// releases within a few read clocks after data is written.
module tb_async_fifo;
    localparam int WIDTH = 8, ADDR_W = 4, DEPTH = 1 << ADDR_W;

    logic wclk = 0, rclk = 0, wrst = 1, rrst = 1;
    logic winc = 0, rinc = 0;
    logic [WIDTH-1:0] wdata = '0;
    logic wfull, rempty;
    logic [WIDTH-1:0] rdata;

    async_fifo #(.WIDTH(WIDTH), .ADDR_W(ADDR_W)) dut (.*);

    real whalf = 5.0, rhalf = 3.7;
    always #(whalf) wclk = ~wclk;
    always #(rhalf) rclk = ~rclk;

    int errors = 0;
    task automatic fail(input string msg);
        errors++;
        if (errors <= 10) $display("[%0t] ERROR: %s", $time, msg);
    endtask

    logic [WIDTH-1:0] q [4096];
    int q_wr = 0, q_rd = 0;          // q_wr written by wclk process, q_rd by rclk process

    // write-side monitor
    always @(posedge wclk) if (!wrst) begin
        if (winc && !wfull) begin q[q_wr % 4096] = wdata; q_wr++; end
        if (q_wr - q_rd > DEPTH) fail($sformatf("more than %0d words in flight: wfull too late", DEPTH));
    end
    // read-side monitor
    always @(posedge rclk) if (!rrst) begin
        if (rinc && !rempty) begin
            if (q_rd >= q_wr) fail("read while FIFO actually empty: rempty released too early");
            else begin
                if (rdata !== q[q_rd % 4096])
                    fail($sformatf("rdata=%02h expected %02h (word #%0d)", rdata, q[q_rd % 4096], q_rd));
                q_rd++;
            end
        end
    end

    int w_pct = 50, r_pct = 50;
    logic [WIDTH-1:0] next_w = 0;
    bit run = 0;
    always @(negedge wclk) if (run) begin
        winc  = ($urandom % 100) < w_pct;
        wdata = next_w;
        if (winc && !wfull) next_w++;
    end
    always @(negedge rclk) if (run) rinc = ($urandom % 100) < r_pct;

    task automatic random_phase(input real wh, input real rh, input int ns);
        whalf = wh; rhalf = rh;
        run = 1;
        for (int i = 0; i < 4; i++) begin
            w_pct = $urandom_range(100, 20); r_pct = $urandom_range(100, 20);
            #(ns / 4);
        end
        run = 0;
        @(negedge wclk) winc = 0;
        // drain
        @(negedge rclk) rinc = 1;
        repeat (DEPTH * 4 + 10) @(posedge rclk);
        @(negedge rclk) rinc = 0;
        if (q_rd != q_wr) fail($sformatf("after drain: wrote %0d, read %0d", q_wr, q_rd));
    endtask

    initial begin
        int accepted;
        $dumpfile("p3.vcd"); $dumpvars(0, tb_async_fifo);
        repeat (4) @(posedge wclk);
        repeat (4) @(posedge rclk);
        @(negedge wclk) wrst = 0;
        @(negedge rclk) rrst = 0;
        repeat (4) @(posedge wclk);

        // capacity: write with no reads until full
        $display("phase 1: capacity check");
        accepted = 0;
        for (int i = 0; i < DEPTH + 8; i++) begin
            @(negedge wclk);
            winc = 1; wdata = next_w;
            @(posedge wclk);
            if (!wfull) begin accepted++; next_w++; end
            #1;
        end
        @(negedge wclk) winc = 0;
        if (accepted != DEPTH) fail($sformatf("capacity: %0d writes accepted before wfull, expected %0d", accepted, DEPTH));
        // rempty must release within a few read clocks of data being there (it is)
        repeat (4) @(posedge rclk);
        if (rempty) fail("rempty still high 4 read clocks after the FIFO was filled");
        @(negedge rclk) rinc = 1;
        repeat (DEPTH * 3) @(posedge rclk);
        @(negedge rclk) rinc = 0;
        if (q_rd != q_wr) fail($sformatf("capacity drain: wrote %0d, read %0d", q_wr, q_rd));

        $display("phase 2: write clock faster than read clock");
        random_phase(2.5, 7.1, 60000);
        $display("phase 3: read clock faster than write clock");
        random_phase(6.3, 2.2, 60000);
        $display("phase 4: nearly equal clocks (slow beat)");
        random_phase(5.0, 5.03, 60000);

        $display("words transferred: %0d", q_rd);
        if (q_rd < 1000) fail("too few words transferred");
        if (errors == 0) $display("*** P3 PASS ***");
        else             $display("*** P3 FAIL: %0d errors ***", errors);
        $finish;
    end
endmodule
