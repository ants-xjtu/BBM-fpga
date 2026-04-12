`timescale 1ns / 1ps

module wbuffer #(
    parameter DATA_WIDTH = 4096,
    parameter ADDR_WIDTH = 4,
    parameter BATCH_SIZE = 8,
    parameter TCQ = 1
)(
    // debug
    output [ADDR_WIDTH:0] d_free_slots,
    output [DATA_WIDTH-1:0] d_r_data_0,
    output [ADDR_WIDTH-1:0] d_r_addr,
    // clock and reset
    input clk,
    input rst_n,
    // read port
    input rd_en,
    input [ADDR_WIDTH-1:0] r_addr,
    output [DATA_WIDTH*BATCH_SIZE-1:0] r_data,
    // write port
    input wr_en,
    input [ADDR_WIDTH-1:0] w_addr,
    input [DATA_WIDTH*BATCH_SIZE-1:0] w_data,
    // alloc port
    output [ADDR_WIDTH-1:0] next_free_addr,
    input alloc_en,
    // free port
    input [ADDR_WIDTH-1:0] return_addr,
    input free_en,
    // cnt
    output [ADDR_WIDTH:0] allocated_wbuffer_cells,
    // start signal
    output reg running // need reset
    );

    localparam BRAM_ADDR_WIDTH = 4;
    localparam BRAM_DATA_WIDTH = 4096;

    localparam RST = 1'b0;
    localparam RUNNING = 1'b1;
    localparam MAX_ADDR = 1 << ADDR_WIDTH;

    // internal reg
    // need reset
    reg [ADDR_WIDTH:0] cnt; // number of used slots
    reg state;
    reg [ADDR_WIDTH-1:0] rst_addr;

    wire [BRAM_ADDR_WIDTH-1:0] b_r_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_r_data [0:BATCH_SIZE-1]; 
    wire [BRAM_ADDR_WIDTH-1:0] b_w_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_w_data [0:BATCH_SIZE-1];

    wire [ADDR_WIDTH-1:0] free_w_data;
    wire free_w_en;

    assign b_r_addr = r_addr;
    assign b_w_addr = w_addr;

    assign d_r_data_0 = b_r_data[0];
    assign d_r_addr = b_r_addr;

    genvar i;

    generate
        for (i = 0; i < BATCH_SIZE; i++) begin
            assign r_data[i * DATA_WIDTH +: DATA_WIDTH] = b_r_data[i];
            assign b_w_data[i] = w_data[i * DATA_WIDTH +: DATA_WIDTH];
        end
    endgenerate

    assign allocated_wbuffer_cells = cnt;

    assign free_w_en = (state == RST) ? 1'b1 : free_en;
    assign free_w_data = (state == RST) ? rst_addr : return_addr;

    always @(posedge clk) begin
        if (~rst_n) begin
            rst_addr <= #TCQ 0;
            state <= #TCQ RST;
            running <= #TCQ 1'b0;
            cnt <= #TCQ 0;
        end
        else begin
            case (state)
                RST : begin
                    running <= #TCQ 1'b0;
                    rst_addr <= #TCQ rst_addr + 1;
                    if (rst_addr == MAX_ADDR - 1) begin
                        state <= #TCQ RUNNING;
                    end
                end
                RUNNING: begin
                    running <= #TCQ 1'b1;
                    if (alloc_en && ~free_en) begin
                        cnt <= #TCQ cnt + 1;
                    end
                    if (~alloc_en && free_en) begin
                        cnt <= #TCQ cnt - 1;
                    end
                end
            endcase
        end
    end
    
    generate
        for (i = 0; i < BATCH_SIZE; i++) begin: wbuffer_data_mem_blk
            wbuffer_data_mem wbuffer_data_mem_i (
                // read port A
                .addra(b_r_addr),
                .clka(clk),
                .douta(b_r_data[i]),
                .ena(rd_en),
                .wea(1'b0),
                // write port B
                .addrb(b_w_addr),
                .clkb(clk),
                .dinb(b_w_data[i]),
                .enb(wr_en),
                .web(wr_en)
            );
        end
    endgenerate

    fwft_fifo #(
        .DATA_WIDTH(ADDR_WIDTH),
        .DEPTH(MAX_ADDR),
        .TCQ(TCQ)
    ) wbuffer_addr_mem_free_list_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // read port
        .rdata(next_free_addr),
        .rdata_valid(),
        .rdata_rd(alloc_en),
        // write port
        .wdata(free_w_data),
        .wdata_valid(free_w_en),
        .wdata_rd(),
        // stats
        .current_depth(d_free_slots)
    );

endmodule
