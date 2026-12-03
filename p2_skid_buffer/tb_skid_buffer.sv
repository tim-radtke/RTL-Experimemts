`timescale 1ns/1ps
// Self-checking testbench for P2 skid_buffer.
// Checks: ordering/no loss, valid/data hold while stalled, full throughput,
// and that s_ready never changes between clock edges (i.e. it is registered).
module tb_skid_buffer;
    localparam int WIDTH = 32;
    logic clk = 0, rst = 1;
    logic s_valid = 0, m_ready = 0;
    logic [WIDTH-1:0] s_data = '0;
    logic s_ready, m_valid;
    logic [WIDTH-1:0] m_data;

    skid_buffer #(.WIDTH(WIDTH)) dut (.*);
    always #5 clk = ~clk;

    int errors = 0, cycle = 0;
    task automatic fail(input string msg);
        errors++;
        if (errors <= 10) $display("[%0t] cycle %0d ERROR: %s", $time, cycle, msg);
    endtask

    // expected-output queue (ring buffer)
    logic [WIDTH-1:0] exp_q [1024];
    int q_wr = 0, q_rd = 0;
    logic [WIDTH-1:0] next_word = 32'h1000_0000;
    int sent = 0, received = 0;

    // previous-cycle state for the AXI-style hold rule
    logic prev_stall = 0;
    logic [WIDTH-1:0] prev_data;

    always @(posedge clk) begin
        if (!rst) begin
            cycle++;
            // hold rule: once m_valid is high and not accepted, it must stay with the same data
            if (prev_stall && (m_valid !== 1'b1 || m_data !== prev_data))
                fail("m_valid dropped or m_data changed while stalled");
            prev_stall = m_valid && !m_ready;
            prev_data  = m_data;
            if (s_valid && s_ready) begin
                exp_q[q_wr % 1024] = s_data; q_wr++; sent++;
            end
            if (m_valid && m_ready) begin
                if (q_rd == q_wr) fail("output word with nothing sent (duplication?)");
                else begin
                    if (m_data !== exp_q[q_rd % 1024])
                        fail($sformatf("m_data=%08h expected %08h", m_data, exp_q[q_rd % 1024]));
                    q_rd++;
                end
                received++;
            end
            if (q_wr - q_rd > 2) fail("more than 2 words buffered: a skid buffer holds at most 2");
        end
    end

    // s_ready must be a flop output: it may only change right after a rising edge
    logic s_ready_after_drive;
    always @(negedge clk) begin
        #1 s_ready_after_drive = s_ready;    // after the testbench drives m_ready/s_valid
    end
    always @(posedge clk) begin
        if (!rst && cycle > 2 && s_ready !== s_ready_after_drive)
            fail("s_ready changed between clock edges: it is combinational (depends on m_ready?)");
    end

    int s_pct = 50, m_pct = 50;
    task automatic drive();
        @(negedge clk);
        // AXI rule for the source: once s_valid is up and not accepted, hold it
        if (!(s_valid && !s_ready)) begin
            s_valid = ($urandom % 100) < s_pct;
            if (s_valid) begin s_data = next_word; next_word++; end
        end
        m_ready = ($urandom % 100) < m_pct;
    endtask

    initial begin
        int t0;
        $dumpfile("p2.vcd"); $dumpvars(0, tb_skid_buffer);
        repeat (3) @(negedge clk);
        rst = 0;
        // throughput: both sides always on -> after warmup, exactly one transfer per cycle
        $display("phase 1: full-throughput streaming");
        s_pct = 100; m_pct = 100;
        repeat (5) drive();
        t0 = received;
        repeat (100) drive();
        if (received - t0 < 99) fail($sformatf("throughput: only %0d transfers in 100 cycles", received - t0));
        // stall/unstall patterns
        $display("phase 2: random stalls");
        for (int i = 0; i < 20000; i++) begin
            if (i % 1000 == 0) begin s_pct = $urandom_range(100, 10); m_pct = $urandom_range(100, 10); end
            drive();
        end
        // drain
        @(negedge clk); s_valid = 0; m_ready = 1;
        repeat (5) @(negedge clk);
        if (sent != received) fail($sformatf("sent %0d but received %0d", sent, received));
        if (sent == 0) fail("nothing was ever accepted");
        $display("sent=%0d received=%0d", sent, received);
        if (errors == 0) $display("*** P2 PASS ***");
        else             $display("*** P2 FAIL: %0d errors ***", errors);
        $finish;
    end
endmodule
