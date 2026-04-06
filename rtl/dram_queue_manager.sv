`timescale 1ns / 1ps

module dram_queue_manager #(
    parameter PD_WIDTH = 32,
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter DRAM_VOQ_FIFO_DEPTH = 1 << 11,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter WBUFFER_ADDR_WIDTH = 7,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // dram enqueue
    input dram_enqueue,
    input [PORT_WIDTH-1:0] dram_enqueue_port,
    input [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket,
    input [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer,
    // dram dequeue
    output dram_voq_pd_valid_out [0:PORT_NUM-1],
    output [PD_WIDTH-1:0] dram_voq_pd_out [0:PORT_NUM-1],
    input dram_voq_pd_rd_out [0:PORT_NUM-1],
    // voq len
    output reg [$clog2(DRAM_VOQ_FIFO_DEPTH)-1:0] dram_voq_depth [0:PORT_NUM-1],
    // start signal
    output reg running // need reset
);
    
    integer j;

    // need reset
    reg dram_voq_pd_valid_in [0:PORT_NUM-1];
    // do not need reset
    reg [PD_WIDTH-1:0] dram_voq_pd_in [0:PORT_NUM-1] = '{default: 0};
    
    wire dram_voq_pd_rd_in [0:PORT_NUM-1];

    // dram voq
    wire [PD_WIDTH-1:0] dram_voq_pd [0:PORT_NUM-1];
    wire dram_voq_pd_valid [0:PORT_NUM-1];
    wire dram_voq_pd_rd [0:PORT_NUM-1];

    wire [$clog2(DRAM_VOQ_FIFO_DEPTH)-1:0] dram_voq_dram_depth [0:PORT_NUM-1];
    wire [1:0] dram_voq_skid_buffer_depth [0:PORT_NUM-1];

    always @(*) begin
        for (j = 0; j < PORT_NUM; j++) begin
            dram_voq_depth[j] = dram_voq_dram_depth[j] + dram_voq_skid_buffer_depth[j];
        end
    end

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
                dram_voq_pd_valid_in[j] <= #TCQ 0;
            end
            else begin
                if (dram_enqueue) begin
                    if (j == dram_enqueue_port) begin
                        dram_voq_pd_in[j] <= #TCQ {dram_enqueue_wbuffer, dram_enqueue_bucket, 1'b1, dram_enqueue_port, dram_enqueue_cell_num};
                        dram_voq_pd_valid_in[j] <= #TCQ 1;
                    end
                    else begin
                        dram_voq_pd_in[j] <= #TCQ 0;
                        dram_voq_pd_valid_in[j] <= #TCQ 0;
                    end
                end
                else begin
                    dram_voq_pd_in[j] <= #TCQ 0;
                    dram_voq_pd_valid_in[j] <= #TCQ 0;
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
            ) dram_voq_i (
                .clk(clk),
                .rst_n(rst_n),
                .wdata(dram_voq_pd_in[i]),
                .wdata_valid(dram_voq_pd_valid_in[i]),
                .wdata_rd(dram_voq_pd_rd_in[i]),
                .rdata(dram_voq_pd[i]),
                .rdata_valid(dram_voq_pd_valid[i]),
                .rdata_rd(dram_voq_pd_rd[i]),
                .current_depth(dram_voq_dram_depth[i])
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
                .wdata(dram_voq_pd[i]),
                .wdata_valid(dram_voq_pd_valid[i]),
                .wdata_rd(dram_voq_pd_rd[i]),
                .rdata(dram_voq_pd_out[i]),
                .rdata_valid(dram_voq_pd_valid_out[i]),
                .rdata_rd(dram_voq_pd_rd_out[i]),
                .current_depth(dram_voq_skid_buffer_depth[i])
            );
        end
    endgenerate

endmodule
