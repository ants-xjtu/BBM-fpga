`timescale 1ns / 1ps

module dram_cell_arbitrator #(
    parameter DATA_WIDTH = 2048,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter CELL_ID_WIDTH = 64,
    parameter DRAM_BUCKET_ADDR_WIDTH = 16,
    localparam DRAM_READ_META_WIDTH = DRAM_BUCKET_ADDR_WIDTH + PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // port 1
    input [DATA_WIDTH-1:0] rdata_in_0,
    input [DRAM_READ_META_WIDTH-1:0] read_meta_in_0,
    input rdata_valid_in_0,
    output reg rdata_rd_in_0,
    // port 2
    input [DATA_WIDTH-1:0] rdata_in_1,
    input [DRAM_READ_META_WIDTH-1:0] read_meta_in_1,
    input rdata_valid_in_1,
    output reg rdata_rd_in_1,
    // output 
    output reg [DATA_WIDTH-1:0] rdata_out,
    output reg [DRAM_READ_META_WIDTH-1:0] read_meta_out,
    output rdata_valid_out,
    input rdata_rd_out,
    // start signal
    output reg running // need reset
    );

    // internal reg
    // need reset
    reg rdata_valid_0;
    reg rdata_valid_1;
    // do not need reset
    reg [DATA_WIDTH-1:0] rdata_0 = 0;
    reg [DRAM_READ_META_WIDTH-1:0] read_meta_0 = 0;
    reg [DATA_WIDTH-1:0] rdata_1 = 0;
    reg [DRAM_READ_META_WIDTH-1:0] read_meta_1 = 0;
    

    wire [CELL_ID_WIDTH-1:0] rdata_id_0;
    wire [CELL_ID_WIDTH-1:0] rdata_id_1;

    assign rdata_id_0 = read_meta_0[CELL_ID_WIDTH-1:0];
    assign rdata_id_1 = read_meta_1[CELL_ID_WIDTH-1:0];

    always @(posedge clk) begin
        if (~rst_n) begin
            rdata_valid_0 <= #TCQ 0;
            rdata_valid_1 <= #TCQ 0;
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
            if (rdata_rd_in_0) begin
                if (rdata_valid_in_0) begin
                    rdata_valid_0 <= #TCQ 1;
                    rdata_0 <= #TCQ rdata_in_0;
                    read_meta_0 <= #TCQ read_meta_in_0;
                end
                else begin
                    rdata_valid_0 <= #TCQ 0;
                    rdata_0 <= #TCQ 0;
                    read_meta_0 <= #TCQ 0;
                end
            end
            if (rdata_rd_in_1) begin
                if (rdata_valid_in_1) begin
                    rdata_valid_1 <= #TCQ 1;
                    rdata_1 <= #TCQ rdata_in_1;
                    read_meta_1 <= #TCQ read_meta_in_1;
                end
                else begin
                    rdata_valid_1 <= #TCQ 0;
                    rdata_1 <= #TCQ 0;
                    read_meta_1 <= #TCQ 0;
                end
            end
        end
    end

    assign rdata_valid_out = rdata_valid_0 || rdata_valid_1;

    always @(*) begin
        if (rdata_valid_0 && rdata_valid_1) begin
            if (rdata_id_0 < rdata_id_1) begin
                rdata_rd_in_0 = rdata_rd_out;
                rdata_rd_in_1 = 0;
                rdata_out = rdata_0;
                read_meta_out = read_meta_0;
            end
            else begin
                rdata_out = rdata_1;
                read_meta_out = read_meta_1;
                rdata_rd_in_1 = rdata_rd_out;
                rdata_rd_in_0 = 0;
            end
        end
        else if (rdata_valid_0) begin
            rdata_out = rdata_0;
            read_meta_out = read_meta_0;
            rdata_rd_in_0 = rdata_rd_out;
            rdata_rd_in_1 = 1;
        end
        else if (rdata_valid_1) begin
            rdata_out = rdata_1;
            read_meta_out = read_meta_1;
            rdata_rd_in_1 = rdata_rd_out;
            rdata_rd_in_0 = 1;
        end
        else begin
            rdata_out = 0;
            read_meta_out = 0;
            rdata_rd_in_1 = 1;
            rdata_rd_in_0 = 1;
        end
    end

endmodule