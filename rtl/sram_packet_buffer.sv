`timescale 1ns / 1ps

module sram_packet_buffer #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter CELL_NUM_WIDTH = 5,
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter SRAM_READ_REQ_FIFO_DEPTH = 512,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter CELL_ID_WIDTH = 64,
    parameter PACKED_CELL_NUM = 30,
    parameter WBUFFER_ADDR_WIDTH = 6,
    parameter READ_DATA_FIFO_DEPTH = 64,
    localparam READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // pkt in
    input [CELL_DATA_WIDTH-1:0] cell_in,
    input cell_valid_in,
    output cell_rd,
    input [PORT_WIDTH-1:0] port_in,
    input [CELL_NUM_WIDTH-1:0] cell_num_in,
    input pkt_valid,
    output next_pkt,
    // pkt decision
    output pkt_drop,
    // congestion manager
    input admission_grant_map [0:PORT_NUM-1],
    output sram_write_en,
    output sram_read_en,
    // sram enqueue
    output sram_enqueue,
    output [PORT_WIDTH-1:0] sram_enqueue_port,
    output [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num,
    output [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer,
    // sram dequeue
    input sram_read_to_tx_in,
    input [PORT_NUM-1:0] sram_dequeue_tx_port_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer_in,
    input [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer_in,
    input [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id_in,
    input sram_read_to_tx_first_in,
    input sram_dequeue_tx_in,
    input sram_read_to_dram_in,
    input [PORT_NUM-1:0] sram_dequeue_dram_port_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer_in,
    input sram_read_to_dram_first_in,
    input sram_dequeue_dram_in,
    output sram_read_to_dram_rd_in,
    output sram_dequeue_out,
    output [PORT_WIDTH-1:0] sram_dequeue_port_out,
    output sram_dequeue_to_dram_out,
    // sram read data
    output sram_read_to_tx_out,
    output sram_read_to_dram_out,
    output [CELL_DATA_WIDTH-1:0] sram_read_data_out,
    output [PORT_WIDTH-1:0] sram_read_port_out,
    output [READ_META_WIDTH-1:0] sram_read_meta_out,
    // credits
    input increase_wbuffer_credit,
    input increase_cell_tx_fifo_credit,
    // stat
    output [WBUFFER_ADDR_WIDTH:0] wbuffer_usage,
    // start signal
    output reg running,
    // debug
    output [SRAM_ADDR_WIDTH-1:0] d_sram_write_addr,
    output [SRAM_ADDR_WIDTH-1:0] d_last_free_addr
);

    // sram write
    wire [CELL_DATA_WIDTH-1:0] cell_write_to_sram;
    wire [SRAM_ADDR_WIDTH-1:0] sram_write_addr;

    // sram read
    wire sram_read_first;
    wire [SRAM_ADDR_WIDTH-1:0] sram_read_addr;
    wire [CELL_DATA_WIDTH-1:0] sram_read_data;
    wire [SRAM_ADDR_WIDTH-1:0] sram_next_allocated_addr;
    wire sram_running;

    // internal reg
    // do not need reset
    reg [PORT_WIDTH-1:0] sram_read_port_in_reg;
    reg [READ_META_WIDTH-1:0] sram_read_meta_in_reg;
    // need reset
    reg sram_read_to_dram_in_reg;
    reg sram_read_to_tx_in_reg;

    wire sram_read_to_dram;
    wire sram_read_to_tx;
    wire [PORT_WIDTH-1:0] sram_read_port;
    wire [PREFETCH_ADDR_WIDTH-1:0] sram_read_prefetch_addr;
    wire [CELL_ID_WIDTH-1:0] sram_read_cell_id;

    wire sram_dequeue;

    assign sram_read_port = sram_dequeue_port_out;
    assign sram_read_en = sram_read_to_dram | sram_read_to_tx;
    assign sram_dequeue_out = sram_dequeue;
    assign sram_dequeue_to_dram_out = sram_read_to_dram;

    // start signal
    wire sram_enqueue_running;
    wire sram_dequeue_running;
    wire sram_data_distribution_running;
    wire on_chip_buffer_running;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ sram_enqueue_running & 
                sram_dequeue_running & 
                sram_data_distribution_running &
                on_chip_buffer_running;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            sram_read_to_tx_in_reg <= #TCQ 0;
            sram_read_to_dram_in_reg <= #TCQ 0;
        end
        else begin
            if (sram_read_en) begin
                sram_read_port_in_reg <= #TCQ sram_read_port;
                sram_read_to_tx_in_reg <= #TCQ sram_read_to_tx;
                sram_read_to_dram_in_reg <= #TCQ sram_read_to_dram;
                sram_read_meta_in_reg <= #TCQ {sram_read_prefetch_addr, sram_read_cell_id};
            end
            else begin
                sram_read_port_in_reg <= #TCQ 0;
                sram_read_to_tx_in_reg <= #TCQ 0;
                sram_read_to_dram_in_reg <= #TCQ 0;
                sram_read_meta_in_reg <= #TCQ 0;
            end
        end
    end

    // debug
    assign d_sram_write_addr = sram_write_addr;

    sram_enqueue #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .TCQ(TCQ)
    ) sram_enqueue_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pkt in
        .port_in(port_in),
        .cell_num_in(cell_num_in),
        .pkt_valid(pkt_valid),
        .next_pkt(next_pkt),
        // sram enqueue
        .pkt_drop(pkt_drop),
        .sram_enqueue(sram_enqueue),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_enqueue_start_buffer(sram_enqueue_start_buffer),
        // cell in
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        // cell out
        .cell_write_to_sram(cell_write_to_sram),
        .sram_write_en(sram_write_en),
        .sram_write_addr(sram_write_addr),
        // congestion manager
        .admission_grant_map(admission_grant_map),
        // start signal
        .running(sram_enqueue_running)
    );

    sram_dequeue #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .TCQ(TCQ)
    ) sram_dequeue_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram dequeue
        .sram_read_to_tx_in(sram_read_to_tx_in),
        .sram_dequeue_tx_port_in(sram_dequeue_tx_port_in),
        .sram_dequeue_tx_start_buffer_in(sram_dequeue_tx_start_buffer_in),
        .sram_dequeue_tx_prefetch_buffer_in(sram_dequeue_tx_prefetch_buffer_in),
        .sram_dequeue_tx_cell_id_in(sram_dequeue_tx_cell_id_in),
        .sram_read_to_tx_first_in(sram_read_to_tx_first_in),
        .sram_dequeue_tx_in(sram_dequeue_tx_in),
        .sram_read_to_dram_in(sram_read_to_dram_in),
        .sram_dequeue_dram_port_in(sram_dequeue_dram_port_in),
        .sram_dequeue_dram_start_buffer_in(sram_dequeue_dram_start_buffer_in),
        .sram_read_to_dram_first_in(sram_read_to_dram_first_in),
        .sram_dequeue_dram_in(sram_dequeue_dram_in),
        .sram_read_to_dram_rd_in(sram_read_to_dram_rd_in),
        // sram read req
        .sram_dequeue(sram_dequeue),
        .sram_dequeue_port_out(sram_dequeue_port_out),
        .sram_dequeue_prefetch_buffer_out(sram_read_prefetch_addr),
        .sram_dequeue_cell_id_out(sram_read_cell_id),
        .sram_read_to_dram_out(sram_read_to_dram),
        .sram_read_to_tx_out(sram_read_to_tx),
        .sram_read_addr(sram_read_addr),
        .sram_read_first(sram_read_first),
        // credits
        .increase_wbuffer_credit(increase_wbuffer_credit),
        .increase_cell_tx_fifo_credit(increase_cell_tx_fifo_credit),
        // stat
        .wbuffer_usage(wbuffer_usage),
        // start signal
        .running(sram_dequeue_running)
    );

    sram_data_distribution #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .TCQ(TCQ)
    ) sram_data_distribution_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram read data in
        .sram_read_data_in(sram_read_data),
        .sram_read_port_in(sram_read_port_in_reg),
        .sram_read_meta_in(sram_read_meta_in_reg),
        .sram_read_to_dram_in(sram_read_to_dram_in_reg),
        .sram_read_to_tx_in(sram_read_to_tx_in_reg),
        // sram read data out
        .sram_read_data_out(sram_read_data_out),
        .sram_read_port_out(sram_read_port_out),
        .sram_read_meta_out(sram_read_meta_out),
        .sram_read_to_dram_out(sram_read_to_dram_out),
        .sram_read_to_tx_out(sram_read_to_tx_out),
        // start signal
        .running(sram_data_distribution_running)
    );

    on_chip_buffer #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .TCQ(TCQ)
    ) on_chip_buffer_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // read port
        .rd_en(sram_read_en),
        .r_addr(sram_read_addr),
        .r_data(sram_read_data),
        // write port
        .wr_en(sram_write_en),
        .w_addr(sram_write_addr),
        .w_data(cell_write_to_sram),
        // alloc port
        .next_free_addr(sram_write_addr),
        .alloc_en(sram_write_en),
        // free port
        .return_addr(sram_read_addr),
        .free_en(sram_read_en),
        .next_allocated_addr(sram_next_allocated_addr),
        .cell_read_first(sram_read_first),
        // start signal
        .running(on_chip_buffer_running),
        // debug
        .d_last_free_addr(d_last_free_addr)
    );

endmodule