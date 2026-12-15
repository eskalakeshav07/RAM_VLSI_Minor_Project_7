// -----------------------------------------------------------------------------
// RAM interface — clocking blocks + modports (Part 4 Q7-Q11)
// Driver drives outputs; monitor samples inputs. No class hard-codes DUT paths.
// -----------------------------------------------------------------------------
interface ram_if (input logic clk, input logic rst_n);
    logic        cs;
    logic        we;
    logic [3:0]  addr;
    logic [7:0]  wdata;
    logic [7:0]  rdata;

    // Driver clocking block: drive outputs before the active sampling edge
    clocking drv_cb @(posedge clk);
        output cs;
        output we;
        output addr;
        output wdata;
        input  rdata;
    endclocking

    // Monitor clocking block: sample after the active edge (race-safe)
    clocking mon_cb @(posedge clk);
        input cs;
        input we;
        input addr;
        input wdata;
        input rdata;
    endclocking

    modport drv (clocking drv_cb,
                 output cs, output we, output addr, output wdata, input rdata);
    modport mon (clocking mon_cb,
                 input cs, input we, input addr, input wdata, input rdata);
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
