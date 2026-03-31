`timescale 1ns / 1ps

module dram_bucket_ref_cnt #(
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter CELL_NUM_WIDTH = 5,
    parameter PACKED_CELL_NUM = 16,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // update ref cnt
    input ref_cnt_update_en,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] ref_cnt_update_addr,
    // free en
    output reg free_dram_bucket, // need reset
    output reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_addr_returned = 0,
    // start signal
    output reg running, // do not need reset
    // debug
    output [CELL_NUM_WIDTH-1:0] d_ref_cnt_read
);

    localparam MAX_DRAM_BUCKET_NUM = 1 << DRAM_BUCKET_ADDR_WIDTH;

    localparam BRAM_ADDR_WIDTH = 14;
    localparam BRAM_DATA_WIDTH = 5;

    localparam RST = 1'b0;
    localparam RUNNING = 1'b1;
    localparam MAX_ADDR = 1 << DRAM_BUCKET_ADDR_WIDTH;

    // internal reg
    // need reset
    reg ref_cnt_update_en_r1;
    reg ref_cnt_update_en_r2;
    reg state;
    reg [BRAM_ADDR_WIDTH-1:0] b_rst_addr;
    reg [BRAM_DATA_WIDTH-1:0] b_rst_data;
    // do not need reset
    reg [CELL_NUM_WIDTH-1:0] ref_cnt_update_r1 = 0;
    reg [CELL_NUM_WIDTH-1:0] ref_cnt_update_r2 = 0;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] ref_cnt_update_addr_r1 = 0;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] ref_cnt_update_addr_r2 = 0;

    // comp
    reg [CELL_NUM_WIDTH-1:0] ref_cnt_next;
    reg [1:0] sel;
    wire [CELL_NUM_WIDTH-1:0] ref_cnt_read;
    wire [BRAM_ADDR_WIDTH-1:0] b_r_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_r_data;
    wire [BRAM_ADDR_WIDTH-1:0] b_w_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_w_data;
    wire b_w_en;

    assign b_r_addr = ref_cnt_update_addr;
    assign ref_cnt_read = b_r_data;
    assign b_w_addr = (running) ? ref_cnt_update_addr_r2 : b_rst_addr;
    assign b_w_data = (running) ? ref_cnt_update_r1 : b_rst_data;
    assign b_w_en = (running) ? ref_cnt_update_en_r2 : 1'b1;

    // debug
    assign d_ref_cnt_read = ref_cnt_read;

    always @(posedge clk) begin
        if (~rst_n) begin
            ref_cnt_update_en_r1 <= #TCQ 0;
            ref_cnt_update_en_r2 <= #TCQ 0;
        end
        else begin
            ref_cnt_update_en_r1 <= #TCQ ref_cnt_update_en;
            ref_cnt_update_en_r2 <= #TCQ ref_cnt_update_en_r1;

            ref_cnt_update_addr_r1 <= #TCQ ref_cnt_update_addr;
            ref_cnt_update_addr_r2 <= #TCQ ref_cnt_update_addr_r1;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            state <= #TCQ RST;
            b_rst_addr <= #TCQ 0;
            b_rst_data <= #TCQ 0;
            running <= #TCQ 0;
            free_dram_bucket <= #TCQ 0;
        end
        else begin
            free_dram_bucket <= #TCQ 0;
            case (state)
                RST : begin
                   b_rst_addr <= #TCQ b_rst_addr + 1;
                   if (b_rst_addr == MAX_ADDR - 1) begin
                        state <= #TCQ RUNNING;
                   end
                end 
                RUNNING: begin
                    running <= #TCQ 1;
                    if (ref_cnt_update_en_r1) begin
                        if (ref_cnt_next == PACKED_CELL_NUM - 1) begin
                            ref_cnt_update_r1 <= #TCQ 0;
                            free_dram_bucket <= #TCQ 1;
                            dram_bucket_addr_returned <= #TCQ ref_cnt_update_addr_r1;
                        end
                        else begin
                            ref_cnt_update_r1 <= #TCQ ref_cnt_next + 1;
                        end
                    end

                    ref_cnt_update_r2 <= #TCQ ref_cnt_update_r1;

                    if (ref_cnt_update_en) begin
                        if (ref_cnt_update_en_r1 && (ref_cnt_update_addr_r1 == ref_cnt_update_addr)) begin
                            sel <= #TCQ 2'b01;
                        end
                        else if (ref_cnt_update_en_r2 && (ref_cnt_update_addr_r2 == ref_cnt_update_addr)) begin
                            sel <= #TCQ 2'b10;
                        end
                        else begin
                            sel <= #TCQ 2'b00;
                        end
                    end
                end 
            endcase
        end
    end

    always @(*) begin
        if (sel == 2'b00) begin
            ref_cnt_next = ref_cnt_read;
        end
        else if (sel == 2'b01) begin
            ref_cnt_next = ref_cnt_update_r1;
        end
        else if (sel == 2'b10) begin
            ref_cnt_next = ref_cnt_update_r2;
        end
        else begin
            ref_cnt_next = ref_cnt_read;
        end
    end

    dram_bucket_ref_cnt_mem dram_bucket_ref_cnt_mem_i (
        // read port
        .clka(clk),
        .addra(b_r_addr),
        .douta(b_r_data),
        .ena(ref_cnt_update_en),
        .wea(1'b0),
        // write port
        .clkb(clk),
        .addrb(b_w_addr),
        .dinb(b_w_data),
        .enb(b_w_en),
        .web(b_w_en)
    );

endmodule
