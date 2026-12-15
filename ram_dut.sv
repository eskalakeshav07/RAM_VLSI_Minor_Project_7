// -----------------------------------------------------------------------------
// Synchronous single-port RAM DUT — 16 words x 8 bits
// Contract (Part 1):
//   - Write  : on posedge clk when cs==1 && we==1  -> mem[addr] <= wdata
//   - Read   : on posedge clk when cs==1 && we==0  -> rdata <= mem[addr]
//              (registered, 1-cycle read latency)
//   - cs==0  : rdata holds its previous value (no write)
//   - Reset  : active-low rst_n clears rdata only; memory is NOT cleared
// -----------------------------------------------------------------------------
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
        if (!rst_n) begin
            rdata <= 8'h00;
        end else begin
            if (cs && we) begin
                mem[addr] <= wdata;
            end
            if (cs && !we) begin
                rdata <= mem[addr];
            end
            // cs == 0 : rdata holds (no write, no read)
        end
    end
endmodule
