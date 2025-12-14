`timescale 1ns / 1ps

module on_chip_buffer_tb(

    );

    parameter DATA_WIDTH = 4;
    parameter ADDR_WIDTH = 4;

    // clock and reset
    reg clk;
    reg rst_n;
    // // read port
    // reg rd_en;
    // reg [ADDR_WIDTH-1:0] r_addr;
    // wire [DATA_WIDTH-1:0] r_data;
    // // write port
    // reg wr_en;
    // reg [ADDR_WIDTH-1:0] w_addr;
    // reg [DATA_WIDTH-1:0] w_data;
    // alloc port
    wire [ADDR_WIDTH-1:0] next_free_addr;
    reg alloc_en;
    // free port
    reg [ADDR_WIDTH-1:0] return_addr;
    wire [ADDR_WIDTH-1:0] next_allocated_addr;
    reg free_en;
    // reg cell_read_first;
    // start signal
    wire running;
    // debug
    wire [ADDR_WIDTH-1:0] d_last_free_addr;

    on_chip_buffer #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // // read port
        // .rd_en(rd_en),
        // .r_addr(r_addr),
        // .r_data(r_data),
        // // write port
        // .wr_en(wr_en),
        // .w_addr(w_addr),
        // .w_data(w_data),
        // alloc port
        .next_free_addr(next_free_addr),
        .alloc_en(alloc_en),
        // free port
        .return_addr(return_addr),
        .next_allocated_addr(next_allocated_addr),
        .free_en(free_en),
        // .cell_read_first(cell_read_first),
        // start 
        .running(running),
        // debug
        .d_last_free_addr(d_last_free_addr)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("on_chip_buffer_tb.vcd");
        $dumpvars(0, on_chip_buffer_tb);
    end

    initial begin
        rst_n = 0;
        // rd_en = 0;
        // wr_en = 0;
        alloc_en = 0;
        free_en = 0; 
        // cell_read_first = 0;

        #11
        rst_n = 1;

        #200
        alloc_en = 1;
        // wr_en = 1;
        // w_addr = next_free_addr; // 0
        // w_data = {256{8'hA5}};

        #10
        // w_addr = next_free_addr; // 1
        // w_data += {256{8'hA5}};

        #10
        // w_addr = next_free_addr; // 2
        // w_data += {256{8'hA5}};

        #10
        // w_addr = next_free_addr; // 3
        // w_data += {256{8'hA5}};

        #10
        alloc_en = 0;
        // wr_en = 0;

        // rd_en = 1;
        // r_addr = 0;
        free_en = 1;
        return_addr = 0; // 0
        // cell_read_first = 1;

        #10
        // cell_read_first = 0;
        return_addr = 1;

        #10
        alloc_en = 1;
        return_addr = 2;
        // wr_en = 1;
        // w_addr = next_free_addr; // 4
        // w_data += {256{8'hA5}};

        #10
        return_addr = 3;
        // w_addr = next_free_addr; // 5
        // w_data += {256{8'hA5}};

        #10
        // rd_en = 0;
        free_en = 0;
        
        // w_addr = next_free_addr; // 6
        // w_data += {256{8'hA5}};
        
        #10
        // w_addr = next_free_addr; // 7
        // w_data += {256{8'hA5}};

        #10
        free_en = 1;
        // rd_en = 1;
        // r_addr = 4;
        return_addr = 4; // 4
        // cell_read_first = 1;

        // w_addr = next_free_addr; // 8
        // w_data += {256{8'hA5}};

        #10
        // cell_read_first = 0;

        // w_addr = next_free_addr; // 9
        // w_data += {256{8'hA5}};

        return_addr = 5;

        #10
        // cell_read_first = 0;

        // w_addr = next_free_addr; // 10
        // w_data += {256{8'hA5}};
        return_addr = 6;

        #10
        // cell_read_first = 0;

        // w_addr = next_free_addr; // 11
        // w_data += {256{8'hA5}};
        return_addr = 7;

        #10
        // r_addr = 8;
        return_addr = 8; // 8
        // cell_read_first = 1;

        // w_addr = next_free_addr; // 12
        // w_data += {256{8'hA5}};

        #10
        return_addr = 9;
        // cell_read_first = 0;

        // w_addr = next_free_addr; // 13
        // w_data += {256{8'hA5}};

        #10
        return_addr = 10;
        // cell_read_first = 0;

        // w_addr = next_free_addr; // 14
        // w_data += {256{8'hA5}};

        #10
        return_addr = 11;
        // cell_read_first = 0;

        // w_addr = next_free_addr; // 15
        // w_data += {256{8'hA5}};

        #10
        // r_addr = 12;
        return_addr = 12; // 12
        // cell_read_first = 1;

        // w_addr = next_free_addr; // 0
        // w_data += {256{8'hA5}};

        #10
        return_addr = 13;
        // cell_read_first = 0; // 1

        // w_addr = next_free_addr; // 1
        // w_data += {256{8'hA5}};

        #10
        return_addr = 14;
        // cell_read_first = 0;

        // w_addr = next_free_addr; // 2
        // w_data += {256{8'hA5}};

        #10
        return_addr = 15;
        // cell_read_first = 0;

        // w_addr = next_free_addr; // 3
        // w_data += {256{8'hA5}};

        #10
        // r_addr = 0;
        return_addr = 0; // 0

        // wr_en = 0;
        alloc_en = 0;
        // cell_read_first = 1;

        #10
        return_addr = 1;
        // cell_read_first = 0;

        #10
        return_addr = 2;
        // cell_read_first = 0;

        #10
        return_addr = 3;
        // cell_read_first = 0;

        #10
        // rd_en = 0;
        free_en = 0; 
        
        #1000;
        $finish;
    end

endmodule
