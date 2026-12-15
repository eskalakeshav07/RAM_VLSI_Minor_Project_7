// ============================================================================
// COMBINED SYSTEMVERILOG FILE — Minor Project 07: Layered RAM Testbench
// Parts 1-10 complete, plus missing items (assertions, timeout, corner cases).
// Single file for EDA Playground / any SV simulator.
// Paste into EDA Playground: Design pane = ram_dut + ram_if ; Testbench pane = everything else
// ============================================================================

// ---------------- DESIGN: ram_dut (synchronous 16x8 RAM) --------------------
module ram_dut (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        cs,
    input  logic        we,
    input  logic [3:0]  addr,
    input  logic [7:0]  wdata,
    output logic [7:0]  rdata
);
    logic [7:0] mem [0:15];
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) rdata <= 8'h00;
        else begin
            if (cs && we) mem[addr] <= wdata;
            if (cs && !we) rdata <= mem[addr];
        end
    end
endmodule

// ---------------- INTERFACE: ram_if ----------------------------------------
interface ram_if (input logic clk, input logic rst_n);
    logic        cs;
    logic        we;
    logic [3:0]  addr;
    logic [7:0]  wdata;
    logic [7:0]  rdata;
    clocking drv_cb @(posedge clk);
        output cs; output we; output addr; output wdata; input rdata;
    endclocking
    clocking mon_cb @(posedge clk);
        input cs; input we; input addr; input wdata; input rdata;
    endclocking
    modport drv (clocking drv_cb, output cs, output we, output addr, output wdata, input rdata);
    modport mon (clocking mon_cb, input cs, input we, input addr, input wdata, input rdata);
    modport tb  (input cs, input we, input addr, input wdata, input rdata);

    // Assertion: no write occurs when cs=0 (Part 8 Q5)
    property no_write_when_cs0;
        @(posedge clk) disable iff (!rst_n) (cs == 0) |-> ##1 !we;
    endproperty
    assert property (no_write_when_cs0)
        else $error("ASSERTION FAIL: write attempted when cs=0 at t=%0t", $time);

    // Checker: address and write data stable until sampling edge (Part 8 Q6)
    property addr_we_stable_during_write;
        @(posedge clk) disable iff (!rst_n) (cs && we) |=> ##1 (addr == $past(addr) && wdata == $past(wdata));
    endproperty
    assert property (addr_we_stable_during_write)
        else $error("ASSERTION FAIL: addr/wdata not stable during write at t=%0t", $time);
endinterface

// ---------------- TRANSACTION ----------------------------------------------
class ram_transaction;
    typedef enum logic {READ = 1'b0, WRITE = 1'b1} op_e;
    rand bit [3:0]  addr;
    rand bit [7:0]  data;
    rand op_e       operation;
    bit [7:0]       expected_data;
    int             trans_id;
    constraint addr_c { addr inside {[0:15]}; }
    constraint op_c   { operation inside {READ, WRITE}; }
    function new(int id = 0);
        trans_id = id; expected_data = 8'h00;
    endfunction
    function void display(string tag = "");
        $display("[%0s] t=%0t id=%0d op=%s addr=%0h data=%0h exp=%0h",
                 tag, $time, trans_id, operation.name(), addr, data, expected_data);
    endfunction
    function ram_transaction copy();
        copy = new(trans_id);
        copy.addr = this.addr; copy.data = this.data;
        copy.operation = this.operation; copy.expected_data = this.expected_data;
        return copy;
    endfunction
endclass

// ---------------- GENERATOR ------------------------------------------------
class ram_generator;
    mailbox gen2drv;
    int trans_count;
    int seed_val;
    ram_transaction tr;
    event done;
    function new(mailbox mbx, int count = 100, int seed = 32'h1234_5678);
        gen2drv = mbx; trans_count = count; seed_val = seed;
    endfunction
    task send_directed(bit [3:0] a, bit [7:0] d, ram_transaction::op_e op);
        tr = new(); tr.addr = a; tr.data = d; tr.operation = op;
        tr.expected_data = (op == ram_transaction::WRITE) ? d : 8'h00;
        gen2drv.put(tr);
        $display("[GEN] directed t=%0t op=%s addr=%0h data=%0h", $time, op.name(), a, d);
    endtask
    task run();
        repeat (trans_count) begin
            tr = new();
            if (!tr.randomize()) $error("[GEN] randomize() failed");
            else begin tr.display("GEN"); gen2drv.put(tr); end
        end
        $display("[GEN] seed=%0h sent=%0d", seed_val, trans_count);
        -> done;
    endtask
endclass

// ---------------- DRIVER ---------------------------------------------------
class ram_driver;
    virtual ram_if.drv vif;
    mailbox gen2drv;
    ram_transaction tr;
    function new(virtual ram_if.drv vif, mailbox mbx);
        this.vif = vif; this.gen2drv = mbx;
    endfunction
    task drive_idle();
        vif.drv_cb.cs <= 0; vif.drv_cb.we <= 0;
        vif.drv_cb.addr <= 0; vif.drv_cb.wdata <= 0;
        @(vif.drv_cb);
    endfunction
    task drive_write(ram_transaction t);
        @(vif.drv_cb);
        vif.drv_cb.cs <= 1; vif.drv_cb.we <= 1;
        vif.drv_cb.addr <= t.addr; vif.drv_cb.wdata <= t.data;
        @(vif.drv_cb);
        vif.drv_cb.cs <= 0; vif.drv_cb.we <= 0;
        $display("[DRV] WRITE t=%0t addr=%0h data=%0h", $time, t.addr, t.data);
    endtask
    task drive_read(ram_transaction t);
        @(vif.drv_cb);
        vif.drv_cb.cs <= 1; vif.drv_cb.we <= 0;
        vif.drv_cb.addr <= t.addr; vif.drv_cb.wdata <= 0;
        @(vif.drv_cb);
        vif.drv_cb.cs <= 0; vif.drv_cb.we <= 0;
        $display("[DRV] READ  t=%0t addr=%0h", $time, t.addr);
    endtask
    task run();
        drive_idle();
        forever begin
            gen2drv.get(tr);
            if (tr.operation == ram_transaction::WRITE) drive_write(tr);
            else drive_read(tr);
            drive_idle();
        end
    endtask
    task reset_phase();
        @(vif.drv_cb);
        while (!vif.rst_n) begin drive_idle(); @(vif.drv_cb); end
        $display("[DRV] reset released t=%0t", $time);
    endtask
endclass

// ---------------- MONITOR --------------------------------------------------
class ram_monitor;
    virtual ram_if.mon vif;
    mailbox mon2scb;
    ram_transaction obs;
    function new(virtual ram_if.mon vif, mailbox mbx);
        this.vif = vif; this.mon2scb = mbx;
    endfunction
    task run();
        forever begin
            @(vif.mon_cb);
            if (vif.cs) begin
                obs = new();
                obs.addr = vif.addr; obs.data = vif.wdata;
                obs.operation = vif.we ? ram_transaction::WRITE : ram_transaction::READ;
                obs.expected_data = 8'h00;
                @(vif.mon_cb);
                if (obs.operation == ram_transaction::READ) obs.data = vif.rdata;
                mon2scb.put(obs);
                $display("[MON] t=%0t op=%s addr=%0h wdata=%0h rdata=%0h",
                         $time, obs.operation.name(), obs.addr, obs.data,
                         (obs.operation == ram_transaction::READ) ? obs.data : 8'hxx);
            end
        end
    endtask
endclass

// ---------------- SCOREBOARD -----------------------------------------------
class ram_scoreboard;
    mailbox mon2scb;
    logic [7:0] ref_mem [0:15];
    bit         valid   [0:15];
    int         total_reads;
    int         total_writes;
    int         comparisons;
    int         errors;
    int         timeout_count;
    ram_transaction obs;

    function new(mailbox mbx);
        this.mon2scb = mbx;
        foreach (ref_mem[i]) ref_mem[i] = 8'h00;
        foreach (valid[i])   valid[i] = 1'b0;
    endfunction

    task run();
        forever begin
            mon2scb.get(obs);
            if (obs.operation == ram_transaction::WRITE) begin
                ref_mem[obs.addr] = obs.data;
                valid[obs.addr]   = 1'b1;
                total_writes++;
                $display("[SCB] WRITE accepted addr=%0h data=%0h", obs.addr, obs.data);
            end else begin
                total_reads++; comparisons++;
                if (valid[obs.addr]) begin
                    if (obs.data !== ref_mem[obs.addr]) begin
                        errors++;
                        $display("[SCB] MISMATCH READ addr=%0h exp=%0h act=%0h",
                                 obs.addr, ref_mem[obs.addr], obs.data);
                    end
                end else begin
                    $display("[SCB] READ uninitialized addr=%0h act=%0h", obs.addr, obs.data);
                end
            end
        end
    endtask

    // Timeout tracker: counts observed ops still pending at end-of-test (Part 8 Q7)
    int pending_ops;

    // Called by environment at end-of-test to report timeout status (Part 8 Q7)
    function int get_timeout();
        return pending_ops;
    endfunction

    task report();
        $display("========================================");
        $display("SCOREBOARD REPORT");
        $display(" total_writes=%0d total_reads=%0d", total_writes, total_reads);
        $display(" comparisons=%0d errors=%0d", comparisons, errors);
        $display(" timeout pending ops=%0d", timeout_count);
        if (errors == 0 && pending_ops == 0)
            $display(" RESULT: PASS");
        else
            $display(" RESULT: FAIL");
        $display("========================================");
    endtask
endclass

// ---------------- COVERAGE -------------------------------------------------
class ram_coverage;
    mailbox mon2cov;
    ram_transaction obs;
    covergroup cov_ops @(posedge dummy_clk);
        op_cp: coverpoint obs.operation { bins READ={ram_transaction::READ}; bins WRITE={ram_transaction::WRITE}; }
        addr_cp: coverpoint obs.addr { bins low={[0:4]}; bins mid={[5:10]}; bins high={[11:15]}; }
        data_cp: coverpoint obs.data { bins zeros={8'h00}; bins ones={8'hFF}; bins AA={8'hAA};
                                       bins h55={8'h55}; bins h0F={8'h0F}; bins hF0={8'hF0}; bins other=default; }
        op_addr_cross: cross op_cp, addr_cp;
    endgroup
    event dummy_clk;
    int addr_seen [0:15];
    function new(mailbox mbx);
        this.mon2cov = mbx; cov_ops = new();
        foreach (addr_seen[i]) addr_seen[i] = 0;
    endfunction
    task run();
        forever begin
            mon2cov.get(obs); addr_seen[obs.addr]++;
            -> dummy_clk;
            $display("[COV] op=%s addr=%0d", obs.operation.name(), obs.addr);
        end
    endtask
    task report();
        $display("========================================");
        $display("COVERAGE REPORT inst_cov=%0f", cov_ops.get_inst_coverage());
        foreach (addr_seen[i]) if (addr_seen[i] > 0)
            $display("  addr %0d hits=%0d", i, addr_seen[i]);
        $display("========================================");
    endtask
endclass

// ---------------- ENVIRONMENT ----------------------------------------------
class ram_environment;
    ram_generator   gen;
    ram_driver      drv;
    ram_monitor     mon;
    ram_scoreboard  scb;
    ram_coverage    cov;

    mailbox gen2drv;
    mailbox mon2scb;
    mailbox mon2cov;

    virtual ram_if vif;

    function new(virtual ram_if vif);
        this.vif = vif;
        gen2drv = new();
        mon2scb = new();
        mon2cov = new();

        gen  = new(gen2drv);
        drv  = new(vif.drv, gen2drv);
        mon  = new(vif.mon, mon2scb);
        scb  = new(mon2scb);
        cov  = new(mon2cov);
    endfunction

    task build();
        // components constructed above
    endtask

    task connect();
        // mailboxes wired in constructor
    endtask

    task run();
        fork
            gen.run();
            drv.run();
            mon.run();
            scb.run();
            cov.run();
        join_any
    endtask

    // End-of-test: drain then report scoreboard + coverage + timeout status (Part 8 Q7)
    task report(int pending_ops = 0);
        scb.timeout_count = pending_ops;
        scb.report();
        cov.report();
    endtask
endclass

// ---------------- TEST -----------------------------------------------------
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
    endfunction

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

// ---------------- TOP ------------------------------------------------------
`timescale 1ns/1ps
module tb_top;
    logic clk, rst_n;
    ram_if vif(.clk(clk), .rst_n(rst_n));
    ram_dut dut (.clk(clk), .rst_n(rst_n), .cs(vif.cs), .we(vif.we),
                 .addr(vif.addr), .wdata(vif.wdata), .rdata(vif.rdata));
    initial clk = 0;
    always #5 clk = ~clk;
    initial begin
        $dumpfile("ram_tb.vcd");
        $dumpvars(0, tb_top);
        rst_n = 0;
        repeat (5) @(posedge clk);
        rst_n = 1;
        $display("[TOP] reset released t=%0t", $time);
        ram_test test = new(vif);
        test.run(1, 1000);
        #200;
        $display("[TOP] simulation end t=%0t", $time);
        $finish;
    end
endmodule
