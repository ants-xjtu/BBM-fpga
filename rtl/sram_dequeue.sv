`timescale 1ns / 1ps

module sram_dequeue #(
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter SRAM_READ_REQ_FIFO_DEPTH = 512,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter CELL_ID_WIDTH = 64,
    parameter PD_CELL_NUM = 16,
    parameter PACKED_CELL_NUM = 30,
    parameter WBUFFER_ADDR_WIDTH = 6,
    parameter READ_DATA_FIFO_DEPTH = 64,
    parameter TCQ = 1
) (
    // debug
    output [WBUFFER_ADDR_WIDTH:0] d_wbuffer_balance,
    output [$clog2(READ_DATA_FIFO_DEPTH):0] d_cell_tx_fifo_balance,
    output [CELL_NUM_WIDTH-1:0] d_wbuffer_credit_req,
    output [CELL_NUM_WIDTH-1:0] d_cell_tx_credit_req,
    output d_decrease_wbuffer_credit,
    output d_decrease_cell_tx_credit,
    // clock and reset
    input clk,
    input rst_n,
    // sram dequeue to port
    input sram_read_to_tx_in,
    input [PORT_WIDTH-1:0] sram_dequeue_tx_port_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer_in,
    input [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer_in,
    input [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id_in,
    input sram_read_to_tx_first_in,
    input sram_dequeue_tx_in,
    // sram dequeue to dram
    input sram_read_to_dram_in,
    input [PORT_WIDTH-1:0] sram_dequeue_dram_port_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer_in,
    input sram_read_to_dram_first_in,
    input sram_dequeue_dram_in,
    output sram_read_to_dram_rd_in,
    // sram read req
    output sram_dequeue,
    output [PORT_WIDTH-1:0] sram_dequeue_port_out,
    output [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_prefetch_buffer_out,
    output [CELL_ID_WIDTH-1:0] sram_dequeue_cell_id_out,
    output sram_read_to_dram_out,
    output sram_read_to_tx_out,
    output [SRAM_ADDR_WIDTH-1:0] sram_read_addr,
    output sram_read_first,
    // credit
    input increase_wbuffer_credit,
    input decrease_wbuffer_credit,
    input increase_cell_tx_fifo_credit,
    // stat
    output [WBUFFER_ADDR_WIDTH:0] wbuffer_usage,
    // start signal
    output reg running
);

    localparam SARM_TO_DRAM_READ_REQ_WIDTH = PORT_WIDTH + SRAM_ADDR_WIDTH + 2;
    localparam SARM_TO_TX_READ_REQ_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH + SARM_TO_DRAM_READ_REQ_WIDTH;

    reg [PORT_WIDTH-1:0] sram_read_to_tx_port_reg;
    reg [PREFETCH_ADDR_WIDTH-1:0] sram_read_to_tx_prefetch_buffer_reg;
    reg [CELL_ID_WIDTH-1:0] sram_read_to_tx_cell_id_reg;
    reg sram_read_to_tx_first_reg;
    reg sram_dequeue_tx_reg;
    reg sram_read_to_tx_valid_reg;

    always @(posedge clk) begin
        if (~rst_n) begin
            sram_read_to_tx_valid_reg <= #TCQ 0;
        end
        else begin
            if (sram_read_to_tx_in) begin
                sram_read_to_tx_valid_reg <= #TCQ 1;
                sram_read_to_tx_port_reg <= #TCQ sram_dequeue_tx_port_in;
                sram_read_to_tx_prefetch_buffer_reg <= #TCQ sram_dequeue_tx_prefetch_buffer_in;
                sram_read_to_tx_cell_id_reg <= #TCQ sram_dequeue_tx_cell_id_in;
                sram_read_to_tx_first_reg <= #TCQ sram_read_to_tx_first_in;
                sram_dequeue_tx_reg <= #TCQ sram_dequeue_tx_in;
            end
            else begin
                sram_read_to_tx_valid_reg <= #TCQ 0;
            end
        end
    end

    wire sram_read_to_tx;
    wire sram_read_to_tx_rd;
    wire [PORT_WIDTH-1:0] sram_dequeue_tx_port;
    wire [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer;
    wire [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer;
    wire [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id;
    wire sram_read_to_tx_first;
    wire sram_dequeue_tx;

    wire sram_read_to_dram;
    wire sram_read_to_dram_rd;
    wire [PORT_WIDTH-1:0] sram_dequeue_dram_port;
    wire [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer;
    wire sram_read_to_dram_first;
    wire sram_dequeue_dram;

    // start signal
    wire sram_read_scheduler_running;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ sram_read_scheduler_running;
        end
    end

    fwft_fifo #(
        .DATA_WIDTH(SARM_TO_TX_READ_REQ_WIDTH),
        .DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) sram_read_to_tx_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata({sram_read_to_tx_prefetch_buffer_reg, sram_read_to_tx_cell_id_reg, sram_read_to_tx_port_reg, sram_dequeue_tx_start_buffer_in, sram_read_to_tx_first_reg, sram_dequeue_tx_reg}),
        .wdata_valid(sram_read_to_tx_valid_reg),
        .wdata_rd(),
        .rdata({sram_dequeue_tx_prefetch_buffer, sram_dequeue_tx_cell_id, sram_dequeue_tx_port, sram_dequeue_tx_start_buffer, sram_read_to_tx_first, sram_dequeue_tx}),
        .rdata_valid(sram_read_to_tx),
        .rdata_rd(sram_read_to_tx_rd)
    );

    fwft_fifo #(
        .DATA_WIDTH(SARM_TO_DRAM_READ_REQ_WIDTH),
        .DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) sram_read_to_dram_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata({sram_dequeue_dram_port_in, sram_dequeue_dram_start_buffer_in, sram_read_to_dram_first_in, sram_dequeue_dram_in}),
        .wdata_valid(sram_read_to_dram_in),
        .wdata_rd(sram_read_to_dram_rd_in),
        .rdata({sram_dequeue_dram_port, sram_dequeue_dram_start_buffer, sram_read_to_dram_first, sram_dequeue_dram}),
        .rdata_valid(sram_read_to_dram),
        .rdata_rd(sram_read_to_dram_rd)
    );

    sram_dequeue_scheduler #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .TCQ(TCQ)
    ) sram_dequeue_scheduler_i (
        // debug
        .d_wbuffer_balance(d_wbuffer_balance),
        .d_wbuffer_credit_req(d_wbuffer_credit_req),
        .d_cell_tx_fifo_balance(d_cell_tx_fifo_balance),
        .d_cell_tx_credit_req(d_cell_tx_credit_req),
        .d_decrease_wbuffer_credit(d_decrease_wbuffer_credit),
        .d_decrease_cell_tx_credit(d_decrease_cell_tx_credit),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram to tx dequeue
        .sram_read_to_tx_in(sram_read_to_tx),
        .sram_dequeue_tx_port(sram_dequeue_tx_port),
        .sram_dequeue_tx_start_buffer(sram_dequeue_tx_start_buffer),
        .sram_dequeue_tx_prefetch_buffer(sram_dequeue_tx_prefetch_buffer),
        .sram_dequeue_tx_cell_id(sram_dequeue_tx_cell_id),
        .sram_read_to_tx_first(sram_read_to_tx_first),
        .sram_dequeue_tx(sram_dequeue_tx),
        .sram_read_to_tx_rd(sram_read_to_tx_rd),
        // sram to dram dequeue
        .sram_read_to_dram_in(sram_read_to_dram),
        .sram_dequeue_dram_port(sram_dequeue_dram_port),
        .sram_dequeue_dram_start_buffer(sram_dequeue_dram_start_buffer),
        .sram_read_to_dram_first(sram_read_to_dram_first),
        .sram_dequeue_dram(sram_dequeue_dram),
        .sram_read_to_dram_rd(sram_read_to_dram_rd),
        // sram read req out
        .sram_dequeue(sram_dequeue),
        .sram_dequeue_port_out(sram_dequeue_port_out),
        .sram_dequeue_prefetch_buffer_out(sram_dequeue_prefetch_buffer_out),
        .sram_dequeue_cell_id_out(sram_dequeue_cell_id_out),
        .sram_read_to_dram_out(sram_read_to_dram_out),
        .sram_read_to_tx_out(sram_read_to_tx_out),
        .sram_read_addr(sram_read_addr),
        .sram_read_first(sram_read_first),
        .sram_read_rd(1'b1),
        // credit
        .increase_wbuffer_credit(increase_wbuffer_credit),
        .decrease_wbuffer_credit(decrease_wbuffer_credit),
        .increase_cell_tx_fifo_credit(increase_cell_tx_fifo_credit),
        // stat
        .wbuffer_usage(wbuffer_usage),
        // start signal
        .running(sram_read_scheduler_running)
    );

endmodule