// -----------------------------------------------------------------------------
// Functional coverage (Part 9)
// -----------------------------------------------------------------------------
class ram_coverage;
    mailbox mon2cov;
    ram_transaction obs;

    covergroup cov_ops @(posedge dummy_clk);
        op_cp: coverpoint obs.operation {
            bins READ  = {ram_transaction::READ};
            bins WRITE = {ram_transaction::WRITE};
        }
        addr_cp: coverpoint obs.addr {
            bins low   = {[0:4]};
            bins mid   = {[5:10]};
            bins high  = {[11:15]};
        }
        data_cp: coverpoint obs.data {
            bins zeros = {8'h00};
            bins ones  = {8'hFF};
            bins AA    = {8'hAA};
            bins h55   = {8'h55};
            bins h0F   = {8'h0F};
            bins hF0   = {8'hF0};
            bins other = default;
        }
        op_addr_cross: cross op_cp, addr_cp;
    endgroup

    event dummy_clk;
    int   addr_seen [0:15];

    function new(mailbox mbx);
        this.mon2cov = mbx;
        cov_ops = new();
        foreach (addr_seen[i]) addr_seen[i] = 0;
    endfunction

    task run();
        forever begin
            mon2cov.get(obs);
            addr_seen[obs.addr]++;
            -> dummy_clk;
            $display("[COV] op=%s addr=%0d", obs.operation.name(), obs.addr);
        end
    endtask

    task report();
        $display("========================================");
        $display("COVERAGE REPORT");
        $display(" covergroup inst=%0p", cov_ops.get_inst_coverage());
        foreach (addr_seen[i]) begin
            if (addr_seen[i] > 0)
                $display("  addr %0d hits=%0d", i, addr_seen[i]);
        end
        $display("========================================");
    endtask
endclass
