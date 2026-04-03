`timescale 1ns / 1ps

module dram_bucket_list #(
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // alloc port
    input alloc_en,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr,
    // free port
    input free_en,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_addr_returned,
    // start signal
    output reg running, // need reset
    // debug
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_dram_bucket_addr_tail
    );

    localparam BRAM_ADDR_WIDTH = 14;

    // internal reset
    // need reset
    reg [BRAM_ADDR_WIDTH-1:0] b_dram_bucket_addr_tail;
    reg state;
    reg [BRAM_ADDR_WIDTH-1:0] b_rst_addr;
    reg [BRAM_ADDR_WIDTH-1:0] b_rst_data;
    reg [BRAM_ADDR_WIDTH-1:0] b_next_dram_bucket_addr_r1;
    reg [BRAM_ADDR_WIDTH-1:0] b_next_dram_bucket_addr_r2;
    reg [BRAM_ADDR_WIDTH-1:0] b_next_dram_bucket_addr_r3;
    reg alloc_en_reg;

    wire [BRAM_ADDR_WIDTH-1:0] b_next_dram_bucket_addr;
    wire [BRAM_ADDR_WIDTH-1:0] b_dram_bucket_addr_returned;

    localparam RST = 1'b0;
    localparam RUNNING = 1'b1;
    localparam MAX_ADDR = 1 << DRAM_BUCKET_ADDR_WIDTH;

    wire [BRAM_ADDR_WIDTH-1:0] b_free_w_addr;
    wire [BRAM_ADDR_WIDTH-1:0] b_free_w_data;
    wire b_free_w_en;

    assign next_dram_bucket_addr = b_next_dram_bucket_addr_r3;
    assign b_dram_bucket_addr_returned = dram_bucket_addr_returned;
    assign b_free_w_data = (state == RST) ? b_rst_data : b_dram_bucket_addr_returned;
    assign b_free_w_addr = (state == RST) ? b_rst_addr : b_dram_bucket_addr_tail;
    assign b_free_w_en = (state == RST) ? 1'b1 : free_en;

    // debug
    assign d_dram_bucket_addr_tail = b_dram_bucket_addr_tail;

    always @(posedge clk) begin
        if (~rst_n) begin
            alloc_en_reg <= #TCQ 0;
        end
        else begin
            alloc_en_reg <= #TCQ alloc_en;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            b_next_dram_bucket_addr_r1 <= #TCQ 0;
            b_next_dram_bucket_addr_r2 <= #TCQ 0;
            b_next_dram_bucket_addr_r3 <= #TCQ 0;
        end
        else begin
            if (alloc_en_reg) begin
                b_next_dram_bucket_addr_r1 <= #TCQ b_next_dram_bucket_addr;
            end
            b_next_dram_bucket_addr_r2 <= #TCQ b_next_dram_bucket_addr_r1;
            b_next_dram_bucket_addr_r3 <= #TCQ b_next_dram_bucket_addr_r2;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            b_dram_bucket_addr_tail <= #TCQ {DRAM_BUCKET_ADDR_WIDTH{1'b1}};
            running <= #TCQ 0;
            state <= #TCQ RST;
            b_rst_addr <= #TCQ 0;
            b_rst_data <= #TCQ 1;
        end
        else begin
            case (state)
                RST : begin
                    b_rst_addr <= #TCQ b_rst_addr + 1;
                    b_rst_data <= #TCQ b_rst_data + 1;
                    if (b_rst_addr == MAX_ADDR - 1) begin
                        state <= #TCQ RUNNING;
                    end
                end 
                RUNNING: begin
                    running <= #TCQ 1'b1;
                    if (free_en) begin
                        b_dram_bucket_addr_tail <= #TCQ b_dram_bucket_addr_returned;
                    end
                end
            endcase
        end
    end

    dram_bucket_mem dram_bucket_mem_i (
        // alloc port
        .clka(clk),
        .addra(b_next_dram_bucket_addr_r3),
        .douta(b_next_dram_bucket_addr),
        .ena(alloc_en),
        .wea(1'b0),
        // free port
        .clkb(clk),
        .addrb(b_free_w_addr),
        .dinb(b_free_w_data),
        .enb(b_free_w_en),
        .web(b_free_w_en)
    );

endmodule
