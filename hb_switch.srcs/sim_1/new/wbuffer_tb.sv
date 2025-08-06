`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/06/2025 01:11:22 PM
// Design Name: 
// Module Name: wbuffer_tb
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module wbuffer_tb(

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
    reg free_en;

    wire [ADDR_WIDTH:0] allocated_wbuffer_cells;

    // debug
    wire [ADDR_WIDTH-1:0] d_last_free_addr;

    wbuffer #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) wbuffer_i (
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
        .free_en(free_en),
        .allocated_wbuffer_cells(allocated_wbuffer_cells),
        .d_last_free_addr(d_last_free_addr)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        rst_n = 0;
        rd_en = 0;
        wr_en = 0;
        alloc_en = 0;
        free_en = 0; 

        #11
        rst_n = 1;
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

        #10
        r_addr += 1;
        return_addr = r_addr;

        #10
        r_addr += 1;
        return_addr = r_addr;

        alloc_en = 1;
        wr_en = 1;
        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1;
        return_addr = r_addr;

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

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};
        #10
        r_addr += 1;
        return_addr = r_addr;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};
        #10
        r_addr += 1;
        return_addr = r_addr;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1;
        return_addr = r_addr;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1;
        return_addr = r_addr;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1;
        return_addr = r_addr;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1;
        return_addr = r_addr;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1;
        return_addr = r_addr;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1;
        return_addr = r_addr;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1;
        return_addr = r_addr;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1;
        return_addr = r_addr;

        alloc_en = 0;
        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1;
        return_addr = r_addr;

        w_addr = next_free_addr;
        w_data += {256{8'hA5}};

        #10
        r_addr += 1;
        return_addr = r_addr;
        wr_en = 0;

        #10
        r_addr += 1;
        return_addr = r_addr;

        #10
        r_addr += 1;
        return_addr = r_addr;

        #10
        r_addr += 1;
        return_addr = r_addr;

        #10
        rd_en = 0;
        free_en = 0;
    end

endmodule
