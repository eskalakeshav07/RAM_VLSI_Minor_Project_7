// -----------------------------------------------------------------------------
// Top-level — clock gen, DUT, interface, launch test (Part 4 Q10)
// -----------------------------------------------------------------------------
`timescale 1ns/1ps
module tb_top;
    logic        clk;
    logic        rst_n;

    ram_if vif(.clk(clk), .rst_n(rst_n));

    // DUT instantiation
    ram_dut dut (
        .clk   (clk),
        .rst_n (rst_n),
        .cs    (vif.cs),
        .we    (vif.we),
        .addr  (vif.addr),
        .wdata (vif.wdata),
        .rdata (vif.rdata)
    );

    // Clock generation
    initial clk = 0;
    always #5 clk = ~clk;   // 10 ns period

    // Reset + test launch
    initial begin
        $dumpfile("ram_tb.vcd");
        $dumpvars(0, tb_top);

        rst_n = 0;
        repeat (5) @(posedge clk);
        rst_n = 1;
        $display("[TOP] reset released t=%0t", $time);

        // Launch directed smoke test (swap test_sel / random_ops as needed)
        // The class-based stimulus is driven by ram_test via the interface.
        // For a self-contained top, we instantiate ram_test here.
        ram_test test = new(vif);
        test.run(1, 1000);

        #200;
        $display("[TOP] simulation end t=%0t", $time);
        $finish;
    end
endmodule
