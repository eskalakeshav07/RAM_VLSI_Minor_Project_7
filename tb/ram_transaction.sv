// -----------------------------------------------------------------------------
// Transaction class (Part 3)
// -----------------------------------------------------------------------------
class ram_transaction;
    typedef enum logic {READ = 1'b0, WRITE = 1'b1} op_e;

    rand bit [3:0]  addr;
    rand bit [7:0]  data;
    rand op_e       operation;
    bit [7:0]       expected_data;   // scoreboard-owned expected read data
    int             trans_id;

    constraint addr_c { addr inside {[0:15]}; }
    constraint op_c   { operation inside {READ, WRITE}; }

    function new(int id = 0);
        trans_id = id;
        expected_data = 8'h00;
    endfunction

    // Print operation, address and data in readable hexadecimal (Q3)
    function void display(string tag = "");
        $display("[%0s] t=%0t id=%0d op=%s addr=%0h data=%0h exp=%0h",
                 tag, $time, trans_id, operation.name(), addr, data, expected_data);
    endfunction

    // Deep copy so a stable transaction survives mailbox hand-off (Q4)
    function ram_transaction copy();
        copy = new(trans_id);
        copy.addr      = this.addr;
        copy.data      = this.data;
        copy.operation = this.operation;
        copy.expected_data = this.expected_data;
        return copy;
    endfunction
endclass
