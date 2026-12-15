// -----------------------------------------------------------------------------
// Driver — drives DUT pins race-safe via clocking block (Part 5 Q4-Q9)
// -----------------------------------------------------------------------------
class ram_driver;
    virtual ram_if.drv vif;
    mailbox gen2drv;
    ram_transaction tr;

    function new(virtual ram_if.drv vif, mailbox mbx);
        this.vif     = vif;
        this.gen2drv = mbx;
    endfunction

    // Idle bus values between transactions (Q7)
    task drive_idle();
        vif.drv_cb.cs   <= 1'b0;
        vif.drv_cb.we   <= 1'b0;
        vif.drv_cb.addr <= 4'h0;
        vif.drv_cb.wdata <= 8'h00;
        @(vif.drv_cb);
    endtask

    task drive_write(ram_transaction t);
        @(vif.drv_cb);
        vif.drv_cb.cs   <= 1'b1;
        vif.drv_cb.we   <= 1'b1;
        vif.drv_cb.addr <= t.addr;
        vif.drv_cb.wdata <= t.data;
        @(vif.drv_cb);                 // hold through sampling edge
        vif.drv_cb.cs   <= 1'b0;
        vif.drv_cb.we   <= 1'b0;
        $display("[DRV] WRITE t=%0t addr=%0h data=%0h", $time, t.addr, t.data);
    endtask

    task drive_read(ram_transaction t);
        @(vif.drv_cb);
        vif.drv_cb.cs   <= 1'b1;
        vif.drv_cb.we   <= 1'b0;
        vif.drv_cb.addr <= t.addr;
        vif.drv_cb.wdata <= 8'h00;
        @(vif.drv_cb);                 // 1-cycle read latency
        // rdata is sampled by monitor next cycle; driver does not sample rdata
        vif.drv_cb.cs   <= 1'b0;
        vif.drv_cb.we   <= 1'b0;
        $display("[DRV] READ  t=%0t addr=%0h", $time, t.addr);
    endtask

    task run();
        drive_idle();
        forever begin
            gen2drv.get(tr);
            if (tr.operation == ram_transaction::WRITE)
                drive_write(tr);
            else
                drive_read(tr);
            drive_idle();   // no unintended idle cycles beyond bus return to idle
        end
    endtask

    // Reset handling: do not drive while reset active (Q8)
    task reset_phase();
        @(vif.drv_cb);
        while (!vif.rst_n) begin
            drive_idle();
            @(vif.drv_cb);
        end
        $display("[DRV] reset released t=%0t", $time);
    endtask
endclass
