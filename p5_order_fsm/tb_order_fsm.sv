`timescale 1ns/1ps
// Self-checking testbench for P5 order_fsm.
// A cycle-accurate reference model runs alongside the DUT; every output is
// compared on every clock. Directed scenarios first, then constrained-random.
module tb_order_fsm;
    localparam int MAX_POS = 100, ACK_TIMEOUT = 8;
    localparam int IDLE = 0, PENDING = 1, LIVE = 2, CXL = 3;

    logic clk = 0, rst = 1;
    logic sig_valid = 0, sig_side = 0, cancel_req = 0;
    logic [15:0] sig_qty = 0, fill_qty = 0;
    logic [31:0] sig_price = 0;
    logic ack_valid = 0, ack_accept = 0, fill_valid = 0, cxl_ack_valid = 0;
    logic ord_valid, ord_side, cxl_valid, risk_reject, ord_rejected;
    logic [15:0] ord_qty, remaining;
    logic [31:0] ord_price;
    logic [1:0]  state;
    logic signed [31:0] position;

    order_fsm #(.MAX_POS(MAX_POS), .ACK_TIMEOUT(ACK_TIMEOUT)) dut (.*);
    always #5 clk = ~clk;

    int errors = 0, cycle = 0;
    string scenario = "reset";
    task automatic fail(input string msg);
        errors++;
        if (errors <= 10) $display("cycle %0d [%s] MISMATCH: %s", cycle, scenario, msg);
        if (errors == 10) $display("... further mismatches suppressed");
    endtask

    // ---------------- reference model ----------------
    int m_state = IDLE, m_pos = 0, m_rem = 0, m_timer = 0, m_side = 0;
    bit m_ord_valid = 0, m_cxl_valid = 0, m_risk = 0, m_rej = 0;
    int m_ord_side = 0, m_ord_qty = 0, m_ord_price = 0;

    int cov_risk = 0, cov_timeout = 0, cov_rej = 0, cov_cancel = 0, cov_filled = 0, cov_cxl_done = 0;
    task automatic model_step();
        int rem_after, proj, delta;
        bit fill_counts;
        m_ord_valid = 0; m_cxl_valid = 0; m_risk = 0; m_rej = 0;
        fill_counts = fill_valid && (m_state == LIVE || m_state == CXL);
        rem_after = m_rem;
        if (fill_counts) begin
            m_pos += m_side ? fill_qty : -fill_qty;
            rem_after = m_rem - fill_qty;
            m_rem = rem_after;
        end
        case (m_state)
            IDLE: if (sig_valid) begin
                delta = sig_side ? sig_qty : -sig_qty;
                proj = m_pos + delta;
                if (proj <= MAX_POS && proj >= -MAX_POS) begin
                    m_ord_valid = 1; m_ord_side = sig_side; m_ord_qty = sig_qty; m_ord_price = sig_price;
                    m_side = sig_side; m_rem = sig_qty; m_timer = 0; m_state = PENDING;
                end else begin m_risk = 1; cov_risk++; end
            end
            PENDING: begin
                if (ack_valid) begin
                    if (ack_accept) m_state = LIVE;
                    else begin m_rej = 1; m_rem = 0; m_state = IDLE; cov_rej++; end
                end else if (m_timer == ACK_TIMEOUT - 1) begin
                    m_cxl_valid = 1; m_state = CXL; cov_timeout++;
                end else m_timer++;
            end
            LIVE: begin
                if (rem_after == 0) begin m_state = IDLE; cov_filled++; end
                else if (cancel_req) begin m_cxl_valid = 1; m_state = CXL; cov_cancel++; end
            end
            CXL: if (cxl_ack_valid || rem_after == 0) begin m_rem = 0; m_state = IDLE; cov_cxl_done++; end
        endcase
    endtask

    // compare (pre-edge DUT outputs vs model's current outputs), then advance the model
    always @(posedge clk) begin
        if (!rst) begin
            cycle++;
            if (state        !== m_state[1:0]) fail($sformatf("state=%0d expected %0d", state, m_state));
            if (ord_valid    !== m_ord_valid)  fail($sformatf("ord_valid=%b expected %b", ord_valid, m_ord_valid));
            if (cxl_valid    !== m_cxl_valid)  fail($sformatf("cxl_valid=%b expected %b", cxl_valid, m_cxl_valid));
            if (risk_reject  !== m_risk)       fail($sformatf("risk_reject=%b expected %b", risk_reject, m_risk));
            if (ord_rejected !== m_rej)        fail($sformatf("ord_rejected=%b expected %b", ord_rejected, m_rej));
            if (position     !== m_pos)        fail($sformatf("position=%0d expected %0d", position, m_pos));
            if (remaining    !== m_rem[15:0])  fail($sformatf("remaining=%0d expected %0d", remaining, m_rem));
            if (m_ord_valid) begin
                if (ord_side  !== m_ord_side[0])      fail($sformatf("ord_side=%b expected %0d", ord_side, m_ord_side));
                if (ord_qty   !== m_ord_qty[15:0])    fail($sformatf("ord_qty=%0d expected %0d", ord_qty, m_ord_qty));
                if (ord_price !== m_ord_price[31:0])  fail($sformatf("ord_price=%0d expected %0d", ord_price, m_ord_price));
            end
            model_step();
        end
    end

    // ---------------- stimulus helpers ----------------
    task automatic idle_inputs();
        sig_valid = 0; cancel_req = 0; ack_valid = 0; fill_valid = 0; cxl_ack_valid = 0;
    endtask
    task automatic tick(int n = 1);
        repeat (n) begin @(negedge clk); idle_inputs(); end
    endtask
    task automatic signal(bit side, int qty, int price);
        @(negedge clk); idle_inputs();
        sig_valid = 1; sig_side = side; sig_qty = qty; sig_price = price;
    endtask
    task automatic ack(bit accept);
        @(negedge clk); idle_inputs(); ack_valid = 1; ack_accept = accept;
    endtask
    task automatic fill(int qty, bit with_cancel = 0);
        @(negedge clk); idle_inputs(); fill_valid = 1; fill_qty = qty; cancel_req = with_cancel;
    endtask
    task automatic cancel();
        @(negedge clk); idle_inputs(); cancel_req = 1;
    endtask
    task automatic cxl_ack();
        @(negedge clk); idle_inputs(); cxl_ack_valid = 1;
    endtask

    // ---------------- random stimulus driven off the model state ----------------
    int p_ack = 30;
    task automatic random_cycle();
        @(negedge clk); idle_inputs();
        sig_side = ($urandom % 2) == 1; sig_qty = $urandom_range(60, 1); sig_price = $urandom;
        case (m_state)
            IDLE:    sig_valid = ($urandom % 100) < 40;
            PENDING: begin
                ack_valid  = ($urandom % 100) < p_ack;
                ack_accept = ($urandom % 100) < 80;
            end
            LIVE: begin
                if (($urandom % 100) < 30) begin
                    fill_valid = 1;
                    fill_qty = (($urandom % 3) == 0) ? m_rem : $urandom_range(m_rem, 1);
                end
                cancel_req = ($urandom % 100) < 8;
            end
            CXL: begin
                if (($urandom % 100) < 15) begin fill_valid = 1; fill_qty = $urandom_range(m_rem, 1); end
                cxl_ack_valid = ($urandom % 100) < 25;
            end
        endcase
        // noise the DUT must ignore in states where these inputs mean nothing
        if (m_state != IDLE && ($urandom % 100) < 10) sig_valid = 1;
        if (m_state != LIVE && ($urandom % 100) < 5)  cancel_req = 1;
        if (m_state != PENDING && ($urandom % 100) < 5) begin ack_valid = 1; ack_accept = ($urandom % 2) == 1; end
        if (m_state != CXL && ($urandom % 100) < 5)  cxl_ack_valid = 1;
    endtask

    initial begin
        $dumpfile("p5.vcd"); $dumpvars(0, tb_order_fsm);
        repeat (3) @(negedge clk);
        rst = 0;

        scenario = "1 buy, ack, full fill";
        signal(1, 10, 1_000_000); tick(2); ack(1); tick(1); fill(10); tick(2);

        scenario = "2 sell, partial fills, cancel, fill during cancel";
        signal(0, 30, 999_900); ack(1); fill(10); fill(5); cancel(); tick(1); fill(5); tick(1); cxl_ack(); tick(2);

        scenario = "3 exchange reject";
        signal(0, 20, 999_800); tick(1); ack(0); tick(2);

        scenario = "4 risk reject (long side)";
        signal(1, 200, 1_000_100); tick(2);
        scenario = "4b risk reject (short side), exact limit allowed";
        signal(0, 91, 1); tick(1); signal(0, 90, 1); tick(1); ack(0); tick(1);   // position is -10 here

        scenario = "5 ack timeout -> cancel";
        signal(1, 5, 1_000_200); tick(ACK_TIMEOUT + 3); cxl_ack(); tick(2);

        scenario = "6 ack on the last honored cycle";
        signal(1, 5, 1_000_300); tick(ACK_TIMEOUT - 1); ack(1); tick(2); fill(5); tick(2);

        scenario = "7 fill + cancel same cycle (partial)";
        signal(0, 12, 999_000); ack(1); fill(4, 1); tick(2); cxl_ack(); tick(1);

        scenario = "8 fill completes the order in the same cycle as cancel_req";
        signal(1, 7, 1_000_000); ack(1); fill(7, 1); tick(3);

        scenario = "9 late ack after timeout is ignored; fill completes during cancel";
        signal(1, 9, 1_000_000); tick(ACK_TIMEOUT + 1); ack(1); fill(9); tick(3);

        scenario = "random";
        for (int i = 0; i < 30000; i++) begin
            if (i % 3000 == 0) p_ack = $urandom_range(40, 5);
            random_cycle();
        end
        tick(3);
        $display("coverage: %0d risk rejects, %0d exchange rejects, %0d ack timeouts, %0d cancels, %0d full fills, %0d cancels completed",
                 cov_risk, cov_rej, cov_timeout, cov_cancel, cov_filled, cov_cxl_done);
        if (errors == 0) $display("*** P5 PASS ***  (%0d cycles checked, final position %0d)", cycle, m_pos);
        else             $display("*** P5 FAIL: %0d mismatches ***", errors);
        $finish;
    end
endmodule
