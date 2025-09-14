`timescale 1ns / 1ps

module sram_dequeue #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter PORT_NUM = 16,
    parameter PORT_WIDTH = 4,
    parameter CELL_NUM_WIDTH = 5,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter SRAM_READ_REQ_FIFO_DEPTH = 32,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter CELL_ID_WIDTH = 64,
    parameter PACKED_CELL_NUM = 30,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // sram dequeue
    input sram_read_to_tx_in,
    input [PORT_WIDTH-1:0] sram_dequeue_tx_port_in,
    input [CELL_NUM_WIDTH-1:0] sram_dequeue_tx_cell_num_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer_in,
    input [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer_in,
    input [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id_in,
    input sram_read_to_tx_first_in,
    input sram_dequeue_tx_in,
    input sram_read_to_dram_in,
    input [PORT_WIDTH-1:0] sram_dequeue_dram_port_in,
    input [CELL_NUM_WIDTH-1:0] sram_dequeue_dram_cell_num_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer_in,
    input sram_read_to_dram_first_in,
    input sram_dequeue_dram_in,
    // sram read req
    output sram_dequeue,
    output [PORT_WIDTH-1:0] sram_dequeue_port_out,
    output [CELL_NUM_WIDTH-1:0] sram_dequeue_cell_num_out,
    output [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_prefetch_buffer_out,
    output [CELL_ID_WIDTH-1:0] sram_dequeue_cell_id_out,
    output sram_read_to_dram_out,
    output sram_read_to_tx_out,
    output [SRAM_ADDR_WIDTH-1:0] sram_read_addr,
    output sram_read_first,
    input sram_read_rd,
    // credit
    output increase_sram_read_to_dram_credit,
    output increase_sram_read_to_tx_credit,
    // start signal
    output reg running
);

    localparam SARM_TO_DRAM_READ_REQ_WIDTH = PORT_WIDTH + CELL_NUM_WIDTH + SRAM_ADDR_WIDTH + 2;
    localparam SARM_TO_TX_READ_REQ_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH + PORT_WIDTH + CELL_NUM_WIDTH + SRAM_ADDR_WIDTH + 2;

    wire sram_read_to_tx_rd_in;
    wire sram_read_to_dram_rd_in;

    wire sram_read_to_tx;
    wire sram_read_to_tx_rd;
    wire [PORT_WIDTH-1:0] sram_dequeue_tx_port;
    wire [CELL_NUM_WIDTH-1:0] sram_dequeue_tx_cell_num;
    wire [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer;
    wire [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer;
    wire [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id;
    wire sram_read_to_tx_first;
    wire sram_dequeue_tx;

    wire sram_read_to_dram;
    wire sram_read_to_dram_rd;
    wire [PORT_WIDTH-1:0] sram_dequeue_dram_port;
    wire [CELL_NUM_WIDTH-1:0] sram_dequeue_dram_cell_num;
    wire [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer;
    wire sram_read_to_dram_first;
    wire sram_dequeue_dram;

    assign increase_sram_read_to_tx_credit = sram_read_to_tx && sram_read_to_tx_rd;
    assign increase_sram_read_to_dram_credit = sram_read_to_dram && sram_read_to_dram_rd;

    wire sram_read_to_tx_running;
    wire sram_read_to_dram_running;
    wire sram_read_scheduler_running;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ sram_read_to_tx_running & 
                sram_read_to_dram_running & 
                sram_read_scheduler_running;
        end
    end

    fwft_fifo #(
        .DATA_WIDTH(SARM_TO_TX_READ_REQ_WIDTH),
        .DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) sram_read_to_tx_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata({sram_dequeue_tx_prefetch_buffer_in, sram_dequeue_tx_cell_id_in, sram_dequeue_tx_port_in, sram_dequeue_tx_cell_num_in, sram_dequeue_tx_start_buffer_in, sram_read_to_tx_first_in, sram_dequeue_tx_in}),
        .wdata_valid(sram_read_to_tx_in),
        .wdata_rd(sram_read_to_tx_rd_in),
        .rdata({sram_dequeue_tx_prefetch_buffer, sram_dequeue_tx_cell_id, sram_dequeue_tx_port, sram_dequeue_tx_cell_num, sram_dequeue_tx_start_buffer, sram_read_to_tx_first, sram_dequeue_tx}),
        .rdata_valid(sram_read_to_tx),
        .rdata_rd(sram_read_to_tx_rd),
        .running(sram_read_to_tx_running)
    );

    fwft_fifo #(
        .DATA_WIDTH(SARM_TO_DRAM_READ_REQ_WIDTH),
        .DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) sram_read_to_dram_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata({sram_dequeue_dram_port_in, sram_dequeue_dram_cell_num_in, sram_dequeue_dram_start_buffer_in, sram_read_to_dram_first_in, sram_dequeue_dram_in}),
        .wdata_valid(sram_read_to_dram_in),
        .wdata_rd(sram_read_to_dram_rd_in),
        .rdata({sram_dequeue_dram_port, sram_dequeue_dram_cell_num, sram_dequeue_dram_start_buffer, sram_read_to_dram_first, sram_dequeue_dram}),
        .rdata_valid(sram_read_to_dram),
        .rdata_rd(sram_read_to_dram_rd),
        .running(sram_read_to_dram_running)
    );

    sram_dequeue_scheduler #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .TCQ(TCQ)
    ) sram_dequeue_scheduler_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram to tx dequeue
        .sram_read_to_tx_in(sram_read_to_tx),
        .sram_dequeue_tx_port(sram_dequeue_tx_port),
        .sram_dequeue_tx_cell_num(sram_dequeue_tx_cell_num),
        .sram_dequeue_tx_start_buffer(sram_dequeue_tx_start_buffer),
        .sram_dequeue_tx_prefetch_buffer(sram_dequeue_tx_prefetch_buffer),
        .sram_dequeue_tx_cell_id(sram_dequeue_tx_cell_id),
        .sram_read_to_tx_first(sram_read_to_tx_first),
        .sram_dequeue_tx(sram_dequeue_tx),
        .sram_read_to_tx_rd(sram_read_to_tx_rd),
        // sram to dram dequeue
        .sram_read_to_dram_in(sram_read_to_dram),
        .sram_dequeue_dram_port(sram_dequeue_dram_port),
        .sram_dequeue_dram_cell_num(sram_dequeue_dram_cell_num),
        .sram_dequeue_dram_start_buffer(sram_dequeue_dram_start_buffer),
        .sram_read_to_dram_first(sram_read_to_dram_first),
        .sram_dequeue_dram(sram_dequeue_dram),
        .sram_read_to_dram_rd(sram_read_to_dram_rd),
        // sram read req out
        .sram_dequeue(sram_dequeue),
        .sram_dequeue_port_out(sram_dequeue_port_out),
        .sram_dequeue_cell_num_out(sram_dequeue_cell_num_out),
        .sram_dequeue_prefetch_buffer_out(sram_dequeue_prefetch_buffer_out),
        .sram_dequeue_cell_id_out(sram_dequeue_cell_id_out),
        .sram_read_to_dram_out(sram_read_to_dram_out),
        .sram_read_to_tx_out(sram_read_to_tx_out),
        .sram_read_addr(sram_read_addr),
        .sram_read_first(sram_read_first),
        .sram_read_rd(sram_read_rd),
        // start signal
        .running(sram_read_scheduler_running)
    );

endmodule