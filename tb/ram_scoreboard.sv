// -----------------------------------------------------------------------------
// Scoreboard — reference memory model, compares observed vs expected (Part 7)
// -----------------------------------------------------------------------------
class ram_scoreboard;
    mailbox mon2scb;
    logic [7:0] ref_mem [0:15];
    bit         valid   [0:15];   // initialized tracking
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
                // Update reference model only when monitor confirms accepted (Q2)
                ref_mem[obs.addr] = obs.data;
                valid[obs.addr]   = 1'b1;
                total_writes++;
                $display("[SCB] WRITE accepted addr=%0h data=%0h", obs.addr, obs.data);
            end else begin
                // READ: compare sampled rdata with reference (Q3)
                total_reads++;
                comparisons++;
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

    task run();
        forever begin
            mon2scb.get(obs);
            pending_ops++;
            if (obs.operation == ram_transaction::WRITE) begin
                // Update reference model only when monitor confirms accepted (Q2)
                ref_mem[obs.addr] = obs.data;
                valid[obs.addr]   = 1'b1;
                total_writes++;
                pending_ops--;
                $display("[SCB] WRITE accepted addr=%0h data=%0h", obs.addr, obs.data);
            end else begin
                // READ: compare sampled rdata with reference (Q3)
                total_reads++;
                comparisons++;
                pending_ops--;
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
