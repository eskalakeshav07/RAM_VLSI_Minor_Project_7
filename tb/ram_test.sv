// -----------------------------------------------------------------------------
// Test — test selection, directed / random / corner cases (Part 8 + Part 10 Q3-Q5)
// -----------------------------------------------------------------------------
class ram_test;
    ram_environment env;
    virtual ram_if  vif;
    mailbox gen2drv;

    // Timeout bound (Part 8 Q7) — test cannot hang forever waiting for a read
    localparam time TIMEOUT_NS = 10_000_000;

    function new(virtual ram_if vif);
        this.vif = vif;
    endfunction

    task reset_phase();
        @(vif.drv);
        while (!vif.rst_n) @(vif.drv);
        $display("[TEST] reset released t=%0t", $time);
    endtask

    // Helper: send one directed transaction (Part 8)
    task send_one(bit [3:0] a, bit [7:0] d, ram_transaction::op_e op);
        ram_transaction t = new();
        t.addr = a; t.data = d; t.operation = op;
        gen2drv.put(t);
    endtask

    // Directed test: single write then read (Part 8 Q1)
    task test_directed_write_read();
        gen2drv = new();
        send_one(4, 8'hA5, ram_transaction::WRITE);
        @(vif.drv); #10;
        send_one(4, 8'h00, ram_transaction::READ);
        repeat (20) @(vif.drv);
    endtask

    // Address 0 and 15 (Part 8 Q2)
    task test_boundary();
        gen2drv = new();
        send_one(0,  8'h00, ram_transaction::WRITE);
        send_one(0,  8'h00, ram_transaction::READ);
        send_one(15, 8'hFF, ram_transaction::WRITE);
        send_one(15, 8'h00, ram_transaction::READ);
        repeat (20) @(vif.drv);
    endtask

    // All addresses ascending (Part 8 Q3)
    task test_all_ascending();
        gen2drv = new();
        for (int a = 0; a < 16; a++) begin
            send_one(a[3:0], (a * 17) % 256, ram_transaction::WRITE);
            @(vif.drv); #10;
            send_one(a[3:0], 8'h00, ram_transaction::READ);
            repeat (8) @(vif.drv);
        end
    endtask

    // All addresses descending (Part 8 Q4)
    task test_all_descending();
        gen2drv = new();
        for (int a = 15; a >= 0; a--) begin
            send_one(a[3:0], (a * 17) % 256, ram_transaction::WRITE);
            @(vif.drv); #10;
            send_one(a[3:0], 8'h00, ram_transaction::READ);
            repeat (8) @(vif.drv);
        end
    endtask

    // Data patterns 00, FF, AA, 55, 0F, F0 (Part 8 Q5)
    task test_patterns();
        gen2drv = new();
        bit [7:0] patterns [6] = '{8'h00, 8'hFF, 8'hAA, 8'h55, 8'h0F, 8'hF0};
        foreach (patterns[i]) begin
            send_one(i[3:0], patterns[i], ram_transaction::WRITE);
            @(vif.drv); #10;
            send_one(i[3:0], 8'h00, ram_transaction::READ);
            repeat (8) @(vif.drv);
        end
    endtask

    // Unique data to every address, verify no aliasing (Part 8 Q6)
    task test_unique_no_aliasing();
        gen2drv = new();
        for (int a = 0; a < 16; a++) begin
            send_one(a[3:0], a[7:0] ^ 8'h3C, ram_transaction::WRITE);
            @(vif.drv); #10;
        end
        for (int a = 0; a < 16; a++) begin
            send_one(a[3:0], 8'h00, ram_transaction::READ);
            repeat (8) @(vif.drv);
        end
    endtask

    // Consecutive writes, consecutive reads, alternating (Part 8 Q7)
    task test_consecutive();
        gen2drv = new();
        // consecutive writes
        for (int a = 0; a < 4; a++) begin
            send_one(a[3:0], 8'h10 + a, ram_transaction::WRITE);
            @(vif.drv); #10;
        end
        // consecutive reads
        for (int a = 0; a < 4; a++) begin
            send_one(a[3:0], 8'h00, ram_transaction::READ);
            @(vif.drv); #10;
        end
        // alternating write/read
        for (int a = 0; a < 4; a++) begin
            send_one(a[3:0], 8'h50 + a, ram_transaction::WRITE);
            @(vif.drv); #10;
            send_one(a[3:0], 8'h00, ram_transaction::READ);
            @(vif.drv); #10;
        end
        repeat (20) @(vif.drv);
    endtask

    // Overwrite + address isolation (Part 7 Q8-Q9)
    task test_overwrite_isolation();
        gen2drv = new();
        send_one(2, 8'h11, ram_transaction::WRITE);
        send_one(2, 8'h99, ram_transaction::WRITE);   // overwrite
        send_one(2, 8'h00, ram_transaction::READ);
        // isolation: write addr 5, neighbors 4 and 6 must be unchanged
        send_one(5, 8'hCC, ram_transaction::WRITE);
        send_one(4, 8'h00, ram_transaction::READ);
        send_one(6, 8'h00, ram_transaction::READ);
        repeat (20) @(vif.drv);
    endtask

    // Random phase with boundary bias toward 0 and 15 via dist (Part 8 Q11)
    task test_random_biased(int ops);
        gen2drv = new();
        for (int i = 0; i < ops; i++) begin
            ram_transaction t = new(i);
            t.constraint_mode(1);
            // dist bias: addresses 0 and 15 weighted 3x
            t.addr_c.dist {[0:15] := 1, 0 := 3, 15 := 3};
            if (!t.randomize()) $error("[TEST] randomize failed");
            gen2drv.put(t);
            @(vif.drv); #5;
        end
        repeat (40) @(vif.drv);
    endtask

    // Reset and protocol corner cases (Part 8 Q14-Q19)
    task test_reset_corners();
        gen2drv = new();

        // Q15/Q16: cs=0 while address/data toggle — no write must occur
        repeat (8) begin
            @(vif.drv);
            vif.drv.do_tick = 1;  // driver holds idle via drv_cb when cs=0
            @(vif.drv);
        end

        // Q14: reset asserted before traffic, during idle, between transactions
        // (spec: reset clears rdata only; memory contents survive)
        send_one(3, 8'hDE, ram_transaction::WRITE);
        @(vif.drv); #10;
        send_one(3, 8'h00, ram_transaction::READ);
        repeat (10) @(vif.drv);
        // idle reset pulse
        vif.rst_n = 0;
        repeat (3) @(vif.drv);
        vif.rst_n = 1;
        repeat (3) @(vif.drv);
        // memory must still hold DEh@3 after reset
        send_one(3, 8'h00, ram_transaction::READ);
        repeat (10) @(vif.drv);

        // Q17: hold same address multiple cycles with changing write data
        for (int i = 0; i < 4; i++) begin
            send_one(7, 8'hA0 + i, ram_transaction::WRITE);
            @(vif.drv); #10;
        end
        send_one(7, 8'h00, ram_transaction::READ);
        repeat (10) @(vif.drv);

        // Q18: output holds when cs=0 (spec) — read addr 7, then go idle, rdata unchanged
        send_one(7, 8'h00, ram_transaction::READ);
        repeat (10) @(vif.drv);

        // Q19: simultaneous reset and requested write — reset has priority, write ignored
        vif.rst_n = 0;
        send_one(9, 8'hFF, ram_transaction::WRITE);   // requested during reset
        repeat (5) @(vif.drv);
        vif.rst_n = 1;
        repeat (3) @(vif.drv);
        send_one(9, 8'h00, ram_transaction::READ);    // must not return FFh
        repeat (10) @(vif.drv);

        $display("[TEST] reset/protocol corner cases complete");
    endtask

    task run(int test_sel = 1, int random_ops = 1000);
        fork
            begin : timeout_bound
                #(TIMEOUT_NS);
                $fatal(1, "[TEST] TIMEOUT: test exceeded %0t ns — aborting (Part 8 Q7)", TIMEOUT_NS);
            end
            begin : stimulus
                reset_phase();
                case (test_sel)
                    1: test_directed_write_read();
                    2: test_boundary();
                    3: test_all_ascending();
                    4: test_all_descending();
                    5: begin
                           test_patterns();
                           test_unique_no_aliasing();
                           test_consecutive();
                           test_overwrite_isolation();
                       end
                    6: test_reset_corners();
                    7: test_random_biased(random_ops);
                    default: begin
                        $display("[TEST] random phase %0d operations", random_ops);
                        gen2drv = new();
                        for (int i = 0; i < random_ops; i++) begin
                            ram_transaction t = new(i);
                            if (!t.randomize()) $error("[TEST] randomize failed");
                            gen2drv.put(t);
                            @(vif.drv); #5;
                        end
                    end
                endcase
                // Drain pending monitored transactions
                repeat (40) @(vif.drv);
                $display("[TEST] drain complete t=%0t", $time);
            end
        join_any
        disable timeout_bound;
        $display("[TEST] run finished t=%0t", $time);
    endtask
endclass
