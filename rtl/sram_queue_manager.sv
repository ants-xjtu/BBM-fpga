`timescale 1ns / 1ps

module sram_queue_manager #(
    parameter PD_WIDTH = 32,
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter SRAM_VOQ_FIFO_DEPTH = 1 << 10,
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
    // sram dequeue
    output sram_voq_pd_valid_out [0:PORT_NUM-1],
    output [PD_WIDTH-1:0] sram_voq_pd_out [0:PORT_NUM-1],
    input sram_voq_pd_rd_out [0:PORT_NUM-1],
    // voq len
    output reg [$clog2(SRAM_VOQ_FIFO_DEPTH)-1:0] sram_voq_depth [0:PORT_NUM-1],
    // start signal
    output reg running // need reset
);

    integer j;

    // sram voq
    // need reset
    reg sram_voq_pd_valid_in [0:PORT_NUM-1];
    // do not need reset
    reg [PD_WIDTH-1:0] sram_voq_pd_in [0:PORT_NUM-1] = '{default: 0};
    
    wire sram_voq_pd_rd_in [0:PORT_NUM-1];
    wire [$clog2(SRAM_VOQ_FIFO_DEPTH)-1:0] sram_voq_sram_depth [0:PORT_NUM-1];
    wire [1:0] sram_voq_skid_buffer_depth [0:PORT_NUM-1];
    
    // sram voq
    wire [PD_WIDTH-1:0] sram_voq_pd [0:PORT_NUM-1];
    wire sram_voq_pd_valid [0:PORT_NUM-1];
    wire sram_voq_pd_rd [0:PORT_NUM-1];
 
    always @(*) begin
        for (j = 0; j < PORT_NUM; j++) begin
            sram_voq_depth[j] = sram_voq_sram_depth[j] + sram_voq_skid_buffer_depth[j];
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
                sram_voq_pd_valid_in[j] <= #TCQ 0;
            end
            else begin
                if (sram_enqueue) begin
                    if (j == sram_enqueue_port) begin
                        sram_voq_pd_in[j] <= #TCQ {sram_enqueue_start_buffer, 1'b0, sram_enqueue_port, sram_enqueue_cell_num};
                        sram_voq_pd_valid_in[j] <= #TCQ 1;
                    end
                    else begin
                        sram_voq_pd_in[j] <= #TCQ 0;
                        sram_voq_pd_valid_in[j] <= #TCQ 0;
                    end
                end
                else begin
                    sram_voq_pd_in[j] <= #TCQ 0;
                    sram_voq_pd_valid_in[j] <= #TCQ 0;
                end
            end
        end
    end

    genvar i;
    generate
        for (i = 0; i < PORT_NUM; i++) begin: sram_voq_set
            fwft_fifo #(
                .DATA_WIDTH(PD_WIDTH),
                .DEPTH(SRAM_VOQ_FIFO_DEPTH),
                .TCQ(TCQ)  
            ) sram_voq_i (
                .clk(clk),
                .rst_n(rst_n),
                .wdata(sram_voq_pd_in[i]),
                .wdata_valid(sram_voq_pd_valid_in[i]),
                .wdata_rd(sram_voq_pd_rd_in[i]),
                .rdata(sram_voq_pd[i]),
                .rdata_valid(sram_voq_pd_valid[i]),
                .rdata_rd(sram_voq_pd_rd[i]),
                .current_depth(sram_voq_sram_depth[i])
            );
        end
    endgenerate

    generate
        for (i = 0; i < PORT_NUM; i++) begin: sram_voq_skid_buffer_set
            fwft_fifo #(
                .DATA_WIDTH(PD_WIDTH),
                .DEPTH(2),
                .TYPE("distributed"),
                .TCQ(TCQ)  
            ) sram_voq_skid_buffer_i (
                .clk(clk),
                .rst_n(rst_n),
                .wdata(sram_voq_pd[i]),
                .wdata_valid(sram_voq_pd_valid[i]),
                .wdata_rd(sram_voq_pd_rd[i]),
                .rdata(sram_voq_pd_out[i]),
                .rdata_valid(sram_voq_pd_valid_out[i]),
                .rdata_rd(sram_voq_pd_rd_out[i]),
                .current_depth(sram_voq_skid_buffer_depth[i])
            );
        end
    endgenerate

endmodule
