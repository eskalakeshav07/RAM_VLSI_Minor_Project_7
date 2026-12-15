// -----------------------------------------------------------------------------
// Generator — creates and sends transactions through a mailbox (Part 5 Q1-Q3)
// -----------------------------------------------------------------------------
class ram_generator;
    mailbox gen2drv;
    int     trans_count;
    int     seed_val;
    ram_transaction tr;
    event   done;

    function new(mailbox mbx, int count = 100, int seed = 32'h1234_5678);
        gen2drv    = mbx;
        trans_count = count;
        seed_val   = seed;
    endfunction

    // Directed sequence: write 8'hA5 to addr 4, then read addr 4 (Q2)
    task send_directed(bit [3:0] a, bit [7:0] d, ram_transaction::op_e op);
        tr = new();
        tr.addr      = a;
        tr.data      = d;
        tr.operation = op;
        tr.expected_data = (op == ram_transaction::WRITE) ? d : 8'h00;
        gen2drv.put(tr);
        $display("[GEN] directed t=%0t op=%s addr=%0h data=%0h",
                 $time, op.name(), a, d);
    endtask

    // Random sequence: at least 100 legal READ/WRITE transactions (Q3)
    task run();
        repeat (trans_count) begin
            tr = new();
            if (!tr.randomize()) begin
                $error("[GEN] randomize() failed");
            end else begin
                tr.display("GEN");
                gen2drv.put(tr);
            end
        end
        $display("[GEN] seed=%0h sent=%0d", seed_val, trans_count);
        -> done;
    endtask
endclass
