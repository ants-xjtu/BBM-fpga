`timescale 1ns / 1ps

module global_shared_mem_tb(

    );

    parameter DATA_WIDTH = 4;
    parameter ADDR_WIDTH = 4;

    reg clk;
    reg rst_n;

    reg rd_en;
    reg [ADDR_WIDTH-1:0] r_addr;
    wire [DATA_WIDTH-1:0] r_data;

    reg wr_en;
    reg [ADDR_WIDTH-1:0] w_addr;
    reg [DATA_WIDTH-1:0] w_data;

    wire [ADDR_WIDTH-1:0] next_free_addr;
    reg alloc_en;

    reg [ADDR_WIDTH-1:0] return_addr;
    wire [ADDR_WIDTH-1:0] next_allocated_addr;
    reg free_en;
    reg cell_read_first_addr;

    // debug
    wire [ADDR_WIDTH-1:0] d_last_free_addr;

    global_shared_mem #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
        .rd_en(rd_en),
        .r_addr(r_addr),
        .r_data(r_data),
        .wr_en(wr_en),
        .w_addr(w_addr),
        .w_data(w_data),
        .next_free_addr(next_free_addr),
        .alloc_en(alloc_en),
        .return_addr(return_addr),
        .next_allocated_addr(next_allocated_addr),
        .free_en(free_en),
        .cell_read_first_addr(cell_read_first_addr),
        .d_last_free_addr(d_last_free_addr)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("global_shared_mem_tb.vcd");
        $dumpvars(0, global_shared_mem_tb);
    end

    initial begin
        rst_n = 0;
        rd_en = 0;
        wr_en = 0;
        alloc_en = 0;
        free_en = 0; 
        cell_read_first_addr = 0;

        #11
        rst_n = 1;

        #10
        alloc_en = 1;
        wr_en = 1;
        w_addr = next_free_addr;
        w_data = {256{8'hA5}};

        #10
        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        alloc_en = 0;
        wr_en = 0;

        rd_en = 1;
        r_addr = 0;
        free_en = 1;
        return_addr = r_addr;
        cell_read_first_addr = 1;

        #10
        r_addr += 1; // 1
        // return_addr = r_addr;
        cell_read_first_addr = 0;

        #10
        r_addr += 1; // 2
        // return_addr = r_addr;

        alloc_en = 1;
        wr_en = 1;
        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1; // 3
        // return_addr = r_addr;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        rd_en = 0;
        free_en = 0;
        
        w_addr = next_free_addr;
        w_data += {256{8'hA5}};
        
        #10
        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        free_en = 1;
        rd_en = 1;
        r_addr = 4;
        return_addr = r_addr;
        cell_read_first_addr = 1;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};
        #10
        r_addr += 1; // 5
        // return_addr = r_addr;
        cell_read_first_addr = 0;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};
        #10
        r_addr += 1; // 6
        // return_addr = r_addr;
        cell_read_first_addr = 0;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1; // 7
        // return_addr = r_addr;
        cell_read_first_addr = 0;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr = 8;
        return_addr = r_addr;
        cell_read_first_addr = 1;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1; // 9
        // return_addr = r_addr;
        cell_read_first_addr = 0;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1; // 10
        // return_addr = r_addr;
        cell_read_first_addr = 0;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1; // 11
        // return_addr = r_addr;
        cell_read_first_addr = 0;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr = 12;
        return_addr = r_addr;
        cell_read_first_addr = 1;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1; // 13
        // return_addr = r_addr;
        cell_read_first_addr = 0;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1; // 14
        // return_addr = r_addr;
        cell_read_first_addr = 0;

        alloc_en = 0;
        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1; // 15
        // return_addr = r_addr;
        cell_read_first_addr = 0;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr = 16;
        return_addr = r_addr;
        wr_en = 0;
        cell_read_first_addr = 1;

        #10
        r_addr += 1; // 17
        // return_addr = r_addr;
        cell_read_first_addr = 0;

        #10
        r_addr += 1; // 18
        // return_addr = r_addr;
        cell_read_first_addr = 0;

        #10
        r_addr += 1; // 19
        // return_addr = r_addr;
        cell_read_first_addr = 0;

        #10
        rd_en = 0;
        free_en = 0; 
        
        #1000;

        $finish;
    end

endmodule
