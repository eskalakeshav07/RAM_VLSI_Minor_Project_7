// -----------------------------------------------------------------------------
// Monitor — observes real DUT pin activity, not generator intent (Part 6)
// -----------------------------------------------------------------------------
class ram_monitor;
    virtual ram_if.mon vif;
    mailbox mon2scb;
    ram_transaction obs;

    function new(virtual ram_if.mon vif, mailbox mbx);
        this.vif     = vif;
        this.mon2scb = mbx;
    endfunction

    task run();
        forever begin
            @(vif.mon_cb);
            // Detect a valid accepted operation using cs and we (Q2)
            if (vif.cs) begin
                obs = new();
                obs.addr      = vif.addr;
                obs.data      = vif.wdata;
                obs.operation = vif.we ? ram_transaction::WRITE : ram_transaction::READ;
                obs.expected_data = 8'h00;

                // For reads, capture rdata at the cycle defined by read latency (Q3)
                // Monitor samples rdata one cycle after a read is observed.
                @(vif.mon_cb);
                if (obs.operation == ram_transaction::READ) begin
                    obs.data = vif.rdata;   // observed read data
                end

                mon2scb.put(obs);
                $display("[MON] t=%0t op=%s addr=%0h wdata=%0h rdata=%0h",
                         $time, obs.operation.name(), obs.addr, obs.data,
                         (obs.operation == ram_transaction::READ) ? obs.data : 8'hxx);
            end
        end
    endtask
endclass
