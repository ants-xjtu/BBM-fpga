`timescale 1ns / 1ps

module sram_queue_manager #(
    parameter PD_WIDTH = 40,
    parameter PORT_NUM = 16,
    parameter PORT_WIDTH = 4,
    parameter CELL_NUM_WIDTH = 5,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter SRAM_VOQ_FIFO_DEPTH = 2048,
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
    output sram_voq_pd_rd_out [0:PORT_NUM-1],
    // start signal
    output reg running
);
    
    // reset tree
    (* keep = "true" *) reg rst_sram_voq_n [0:PORT_NUM-1] = '{default: 0};

    integer j;
    always @(posedge clk) begin
        for (j = 0; j < PORT_NUM; j++) begin
            rst_sram_voq_n[j] <= #TCQ rst_n;
        end
    end

    // sram voq
    reg [PD_WIDTH-1:0] sram_voq_pd_in [0:PORT_NUM-1] = '{default: 0};
    reg sram_voq_pd_valid_in [0:PORT_NUM-1] = '{default: 0};
    wire sram_voq_pd_rd_in [0:PORT_NUM-1];

    // start signal
    reg internal_running [0:PORT_NUM-1] = '{default: 0};
    wire sram_voq_running [0:PORT_NUM-1];

    always @(*) begin
        running = 1;
        for (j = 0; j < PORT_NUM; j++) begin
            if ((~internal_running[j]) || (~sram_voq_running[j])) begin
                running = 0;
                break;
            end
        end
    end

    always @(posedge clk) begin
        for (j = 0; j < PORT_NUM; j++) begin
            if (~rst_sram_voq_n[j]) begin
                sram_voq_pd_valid_in[j] <= #TCQ 0;
                internal_running[j] <= #TCQ 0;
            end
            else begin
                internal_running[j] <= #TCQ 1;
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
                .rst_n(rst_sram_voq_n[i]),
                .wdata(sram_voq_pd_in[i]),
                .wdata_valid(sram_voq_pd_valid_in[i]),
                .wdata_rd(sram_voq_pd_rd_in[i]),
                .rdata(sram_voq_pd_out[i]),
                .rdata_valid(sram_voq_pd_valid_out[i]),
                .rdata_rd(sram_voq_pd_rd_out[i]),
                .running(sram_voq_running[i])
            );
        end
    endgenerate

endmodule