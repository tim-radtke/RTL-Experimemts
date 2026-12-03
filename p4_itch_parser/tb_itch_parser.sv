`timescale 1ns/1ps
// Self-checking testbench for P4 itch_parser.
// Builds MoldUDP64 packets byte by byte, keeps an ordered list of expected
// events, and compares every output pulse against it. Latency-agnostic.
module tb_itch_parser;
    logic clk = 0, rst = 1;
    logic in_valid = 0, in_last = 0;
    logic [7:0] in_data = 0;
    logic        add_valid, add_side, del_valid, exe_valid, gap_valid;
    logic [63:0] add_order_ref, add_stock, del_order_ref, exe_order_ref, gap_expected, gap_received;
    logic [31:0] add_shares, add_price, exe_shares;

    itch_parser dut (.*);
    always #5 clk = ~clk;

    int errors = 0;
    task automatic fail(input string msg);
        errors++;
        if (errors <= 10) $display("[%0t] ERROR: %s", $time, msg);
    endtask

    // ---------------- expected events ----------------
    localparam int MAXEV = 20000;
    byte         ev_kind  [MAXEV];       // "A", "D", "E", "G"
    logic [63:0] ev_ref   [MAXEV];       // ref, or gap expected
    logic [63:0] ev_stock [MAXEV];       // stock, or gap received
    logic [31:0] ev_shares[MAXEV];
    logic [31:0] ev_price [MAXEV];
    logic        ev_side  [MAXEV];
    int ev_wr = 0, ev_rd = 0;
    int n_add = 0, n_del = 0, n_exe = 0, n_gap = 0, n_skip = 0;

    function automatic string kind_name(byte k);
        return $sformatf("%s", k);
    endfunction

    task automatic expect_ev(byte k, logic [63:0] r, logic [63:0] st, logic [31:0] sh, logic [31:0] pr, logic sd);
        ev_kind[ev_wr] = k; ev_ref[ev_wr] = r; ev_stock[ev_wr] = st;
        ev_shares[ev_wr] = sh; ev_price[ev_wr] = pr; ev_side[ev_wr] = sd;
        ev_wr++;
    endtask

    task automatic check_ev(byte k);
        if (ev_rd >= ev_wr) fail($sformatf("unexpected '%s' output pulse", kind_name(k)));
        else if (ev_kind[ev_rd] != k) begin
            // treat it as an extra pulse: don't consume the expected event
            fail($sformatf("got '%s' pulse, expected '%s' next (event #%0d)", kind_name(k), kind_name(ev_kind[ev_rd]), ev_rd));
        end
        else begin
        case (k)
            "A": begin
                if (add_order_ref !== ev_ref[ev_rd])   fail($sformatf("A order_ref %h exp %h", add_order_ref, ev_ref[ev_rd]));
                if (add_side      !== ev_side[ev_rd])  fail($sformatf("A side %b exp %b", add_side, ev_side[ev_rd]));
                if (add_shares    !== ev_shares[ev_rd]) fail($sformatf("A shares %0d exp %0d", add_shares, ev_shares[ev_rd]));
                if (add_stock     !== ev_stock[ev_rd]) fail($sformatf("A stock '%s' exp '%s'", add_stock, ev_stock[ev_rd]));
                if (add_price     !== ev_price[ev_rd]) fail($sformatf("A price %0d exp %0d", add_price, ev_price[ev_rd]));
            end
            "D": if (del_order_ref !== ev_ref[ev_rd]) fail($sformatf("D order_ref %h exp %h", del_order_ref, ev_ref[ev_rd]));
            "E": begin
                if (exe_order_ref !== ev_ref[ev_rd])    fail($sformatf("E order_ref %h exp %h", exe_order_ref, ev_ref[ev_rd]));
                if (exe_shares    !== ev_shares[ev_rd]) fail($sformatf("E shares %0d exp %0d", exe_shares, ev_shares[ev_rd]));
            end
            "G": begin
                if (gap_expected !== ev_ref[ev_rd])   fail($sformatf("gap_expected %0d exp %0d", gap_expected, ev_ref[ev_rd]));
                if (gap_received !== ev_stock[ev_rd]) fail($sformatf("gap_received %0d exp %0d", gap_received, ev_stock[ev_rd]));
            end
        endcase
        ev_rd++;
        end
    endtask

    always @(posedge clk) if (!rst) begin
        if (gap_valid) check_ev("G");
        if (add_valid) check_ev("A");
        if (del_valid) check_ev("D");
        if (exe_valid) check_ev("E");
    end

    // ---------------- packet builder ----------------
    byte pkt [4096];
    int  plen;
    task automatic put8(logic [7:0] b);   pkt[plen] = b; plen++; endtask
    task automatic put16(logic [15:0] v); put8(v[15:8]); put8(v[7:0]); endtask
    task automatic put32(logic [31:0] v); put16(v[31:16]); put16(v[15:0]); endtask
    task automatic put48(logic [47:0] v); put16(v[47:32]); put32(v[31:0]); endtask
    task automatic put64(logic [63:0] v); put32(v[63:32]); put32(v[31:0]); endtask
    task automatic put_common();          // locate(2) tracking(2) timestamp(6)
        put16($urandom); put16($urandom); put48({$urandom, $urandom});
    endtask

    function automatic logic [63:0] rand64(); return {$urandom, $urandom}; endfunction

    logic [63:0] symbols [6];
    initial begin
        symbols[0] = "AAPL    "; symbols[1] = "MSFT    "; symbols[2] = "NVDA    ";
        symbols[3] = "QQQ     "; symbols[4] = "SPY     "; symbols[5] = "TSLA    ";
    end

    task automatic msg_add(logic [63:0] r, bit buy, logic [31:0] sh, logic [63:0] st, logic [31:0] pr);
        put16(16'd36); put8("A"); put_common(); put64(r); put8(buy ? "B" : "S");
        put32(sh); put64(st); put32(pr);
        expect_ev("A", r, st, sh, pr, buy); n_add++;
    endtask
    task automatic msg_del(logic [63:0] r);
        put16(16'd19); put8("D"); put_common(); put64(r);
        expect_ev("D", r, 0, 0, 0, 0); n_del++;
    endtask
    task automatic msg_exe(logic [63:0] r, logic [31:0] sh);
        put16(16'd31); put8("E"); put_common(); put64(r); put32(sh); put64(rand64());
        expect_ev("E", r, 0, sh, 0, 0); n_exe++;
    endtask
    // a message type the parser must skip: random body of the given length
    task automatic msg_other(byte t, int len);
        put16(len[15:0]); put8(t);
        for (int i = 1; i < len; i++) put8($urandom);
        n_skip++;
    endtask

    logic [63:0] seq = 64'd1000;
    bit first_packet = 1;

    task automatic begin_packet(int count, logic [63:0] s);
        plen = 0;
        put64("SESSION1"); put16("00");              // 10-byte session
        put64(s); put16(count[15:0]);
    endtask

    int bubble_pct = 0;
    task automatic send_packet();
        for (int i = 0; i < plen; i++) begin
            @(negedge clk);
            while (($urandom % 100) < bubble_pct) begin
                in_valid = 0; in_last = 0; in_data = $urandom;
                @(negedge clk);
            end
            in_valid = 1; in_data = pkt[i]; in_last = (i == plen - 1);
        end
        @(negedge clk); in_valid = 0; in_last = 0;
    endtask

    // random packet: n messages of mixed types; optionally jump the sequence (gap)
    task automatic random_packet(bit inject_gap);
        int n;
        logic [63:0] s;
        byte others [6];
        int  olen  [6];
        others[0] = "S"; olen[0] = 12;   // system event
        others[1] = "R"; olen[1] = 39;   // stock directory
        others[2] = "F"; olen[2] = 40;   // add order WITH MPID: must not be treated as 'A'
        others[3] = "X"; olen[3] = 23;   // order cancel
        others[4] = "U"; olen[4] = 35;   // order replace
        others[5] = "P"; olen[5] = 44;   // trade
        n = $urandom_range(5, 0);        // 0 = heartbeat
        s = seq;
        if (inject_gap) s = seq + $urandom_range(50, 1);
        if (!first_packet && s != seq) begin expect_ev("G", seq, s, 0, 0, 0); n_gap++; end
        begin_packet(n, s);
        for (int m = 0; m < n; m++) begin
            case ($urandom % 4)
                0: msg_add(rand64(), $urandom % 2, $urandom_range(10000, 1), symbols[$urandom % 6], $urandom);
                1: msg_del(rand64());
                2: msg_exe(rand64(), $urandom_range(10000, 1));
                3: begin int k = $urandom % 6; msg_other(others[k], olen[k]); end
            endcase
        end
        seq = s + n;
        first_packet = 0;
        send_packet();
    endtask

    initial begin
        $dumpfile("p4.vcd"); $dumpvars(0, tb_itch_parser);
        repeat (3) @(negedge clk);
        rst = 0;

        $display("phase 1: directed packet (A, D, E with known values)");
        begin_packet(3, seq);
        msg_add(64'h0000_0000_0001_E240, 1, 32'd100, "AAPL    ", 32'd1_895_000);   // 189.5000
        msg_exe(64'h0000_0000_0001_E240, 32'd40);
        msg_del(64'h0000_0000_0001_E240);
        seq = seq + 3; first_packet = 0;
        send_packet();

        $display("phase 2: skip unknown types, including 'F' (looks like an add)");
        begin_packet(4, seq);
        msg_other("S", 12);
        msg_other("F", 40);
        msg_add(64'hDEAD_BEEF_0000_0001, 0, 32'd250, "NVDA    ", 32'd1_401_234);
        msg_other("P", 44);
        seq = seq + 4;
        send_packet();

        $display("phase 3: heartbeat (0 messages), then a sequence gap");
        begin_packet(0, seq); send_packet();
        random_packet(1);

        $display("phase 3b: reset mid-stream; first packet after reset must not report a gap");
        repeat (5) @(negedge clk);
        rst = 1; repeat (2) @(negedge clk); rst = 0;
        first_packet = 1; seq = seq + 777;
        random_packet(0);

        $display("phase 4: random packets, back-to-back bytes");
        bubble_pct = 0;
        repeat (300) random_packet(($urandom % 10) == 0);

        $display("phase 5: random packets with idle cycles mid-packet");
        bubble_pct = 30;
        repeat (300) random_packet(($urandom % 10) == 0);

        repeat (10) @(negedge clk);
        if (ev_rd != ev_wr) fail($sformatf("%0d expected events never came out (first missing: '%s')",
                                           ev_wr - ev_rd, kind_name(ev_kind[ev_rd])));
        $display("events: %0d add, %0d delete, %0d exec, %0d gaps, %0d skipped msgs", n_add, n_del, n_exe, n_gap, n_skip);
        if (errors == 0) $display("*** P4 PASS ***");
        else             $display("*** P4 FAIL: %0d errors ***", errors);
        $finish;
    end
endmodule
