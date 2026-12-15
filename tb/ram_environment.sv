// -----------------------------------------------------------------------------
// Environment — connects generator, driver, monitor, scoreboard, coverage (Part 10)
// -----------------------------------------------------------------------------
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
