`timescale 1ns / 1ps

module unified_queue_manager #(
    parameter PD_WIDTH = 40,
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter SRAM_VOQ_FIFO_DEPTH = 2048,
    parameter DRAM_VOQ_FIFO_DEPTH = 65536,
    parameter DRAM_BUCKET_ADDR_WIDTH = 18,
    parameter WBUFFER_ADDR_WIDTH = 7,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // sram enqueue
    input sram_enqueue,
    input [PORT_WIDTH-1:0] sram_enqueue_port,
    input [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num,
    input [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer,
    // dram enqueue
    input dram_enqueue,
    input [PORT_WIDTH-1:0] dram_enqueue_port,
    input [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket,
    input [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer,
    // dequeue
    output voq_pd_valid_out [0:PORT_NUM-1],
    output [PD_WIDTH-1:0] voq_pd_out [0:PORT_NUM-1],
    input voq_pd_rd_out [0:PORT_NUM-1],
    // start signal
    output reg running // need reset
);

    localparam VOQ_FIFO_DEPTH = SRAM_VOQ_FIFO_DEPTH + DRAM_VOQ_FIFO_DEPTH;
    
    integer j;

    // need reset
    reg voq_pd_valid_in [0:PORT_NUM-1];
    // do not need reset
    reg [PD_WIDTH-1:0] voq_pd_in [0:PORT_NUM-1] = '{default: 0};
    
    wire voq_pd_rd_in [0:PORT_NUM-1];

    // dram voq
    wire [PD_WIDTH-1:0] voq_pd [0:PORT_NUM-1];
    wire voq_pd_valid [0:PORT_NUM-1];
    wire voq_pd_rd [0:PORT_NUM-1];

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end 
        else begin
            running <= #TCQ 1;
        end
    end

    always @(posedge clk) begin
        for (j = 0; j < PORT_NUM; j++) begin
            if (~rst_n) begin
                voq_pd_valid_in[j] <= #TCQ 0;
            end
            else begin
                if (dram_enqueue) begin
                    if (j == dram_enqueue_port) begin
                        voq_pd_in[j] <= #TCQ {dram_enqueue_wbuffer, dram_enqueue_bucket, 1'b1, dram_enqueue_port, dram_enqueue_cell_num};
                        voq_pd_valid_in[j] <= #TCQ 1;
                    end
                    else begin
                        voq_pd_in[j] <= #TCQ 0;
                        voq_pd_valid_in[j] <= #TCQ 0;
                    end
                end
                else if (sram_enqueue) begin
                    if (j == sram_enqueue_port) begin
                        voq_pd_in[j] <= #TCQ {sram_enqueue_start_buffer, 1'b0, sram_enqueue_port, sram_enqueue_cell_num};
                        voq_pd_valid_in[j] <= #TCQ 1;
                    end
                    else begin
                        voq_pd_in[j] <= #TCQ 0;
                        voq_pd_valid_in[j] <= #TCQ 0;
                    end
                end
                else begin
                    voq_pd_in[j] <= #TCQ 0;
                    voq_pd_valid_in[j] <= #TCQ 0;
                end
            end
        end
    end

    genvar i;
    generate
        for (i = 0; i < PORT_NUM; i++) begin: dram_voq_set
            fwft_fifo #(
                .DATA_WIDTH(PD_WIDTH),
                .DEPTH(DRAM_VOQ_FIFO_DEPTH),
                .TCQ(TCQ)
            ) voq_i (
                .clk(clk),
                .rst_n(rst_n),
                .wdata(voq_pd_in[i]),
                .wdata_valid(voq_pd_valid_in[i]),
                .wdata_rd(voq_pd_rd_in[i]),
                .rdata(voq_pd[i]),
                .rdata_valid(voq_pd_valid[i]),
                .rdata_rd(voq_pd_rd[i])
            );
        end
    endgenerate

    generate
        for (i = 0; i < PORT_NUM; i++) begin: dram_voq_skid_buffer_set
            fwft_fifo #(
                .DATA_WIDTH(PD_WIDTH),
                .DEPTH(2),
                .TYPE("distributed"),
                .TCQ(TCQ)  
            ) dram_voq_skid_buffer_i (
                .clk(clk),
                .rst_n(rst_n),
                .wdata(voq_pd[i]),
                .wdata_valid(voq_pd_valid[i]),
                .wdata_rd(voq_pd_rd[i]),
                .rdata(voq_pd_out[i]),
                .rdata_valid(voq_pd_valid_out[i]),
                .rdata_rd(voq_pd_rd_out[i])
            );
        end
    endgenerate

endmodule