`timescale 1ns / 1ps

module dram_queue_manager #(
    parameter PD_WIDTH = 40,
    parameter PORT_NUM = 16,
    parameter PORT_WIDTH = 4,
    parameter CELL_NUM_WIDTH = 5,
    parameter DRAM_VOQ_FIFO_DEPTH = 65536,
    parameter DRAM_BUCKET_ADDR_WIDTH = 16,
    parameter WBUFFER_ADDR_WIDTH = 8,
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
    // start signal
    output reg running // need reset
);
    
    // reset tree
    // (* keep = "true" *) reg rst_dram_voq_n [0:PORT_NUM-1] = '{default: 0};

    integer j;
    // always @(posedge clk) begin
    //     for (j = 0; j < PORT_NUM; j++) begin
    //         rst_dram_voq_n[j] <= #TCQ rst_n;
    //     end
    // end

    // dram voq
    // need reset
    reg dram_voq_pd_valid_in [0:PORT_NUM-1];
    // do not need reset
    reg [PD_WIDTH-1:0] dram_voq_pd_in [0:PORT_NUM-1] = '{default: 0};
    
    wire dram_voq_pd_rd_in [0:PORT_NUM-1];

    // start signal
    reg internal_running;
    wire dram_voq_running [0:PORT_NUM-1];

    always @(*) begin
        internal_running = 1;
        for (j = 0; j < PORT_NUM; j++) begin
            if (~dram_voq_running[j]) begin
                internal_running = 0;
                break;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end 
        else begin
            running <= #TCQ internal_running;
        end       
    end

    always @(posedge clk) begin
        for (j = 0; j < PORT_NUM; j++) begin
            if (~rst_n) begin
                dram_voq_pd_valid_in[j] <= #TCQ 0;
            end
            // if (~rst_dram_voq_n[j]) begin
            //     dram_voq_pd_valid_in[j] <= #TCQ 0;
            //     internal_running[j] <= #TCQ 0;
            // end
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
                .rdata(dram_voq_pd_out[i]),
                .rdata_valid(dram_voq_pd_valid_out[i]),
                .rdata_rd(dram_voq_pd_rd_out[i]),
                .running(dram_voq_running[i])
            );
        end
    endgenerate

endmodule