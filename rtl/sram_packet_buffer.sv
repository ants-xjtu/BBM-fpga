`timescale 1ns / 1ps

module sram_packet_buffer #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter CELL_NUM_WIDTH = 5,
    parameter PORT_NUM = 16,
    parameter PORT_WIDTH = 4,
    parameter SRAM_READ_REQ_FIFO_DEPTH = 32,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter CELL_ID_WIDTH = 64,
    parameter PACKED_CELL_NUM = 30,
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
    input [SRAM_ADDR_WIDTH:0] free_sram_cells,
    input [SRAM_ADDR_WIDTH:0] sram_voq_len [0:PORT_NUM-1],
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
    input [CELL_NUM_WIDTH-1:0] sram_dequeue_tx_cell_num_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer_in,
    input [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer_in,
    input [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id_in,
    input sram_read_to_tx_first_in,
    input sram_dequeue_tx_in,
    input sram_read_to_dram_in,
    input [PORT_NUM-1:0] sram_dequeue_dram_port_in,
    input [CELL_NUM_WIDTH-1:0] sram_dequeue_dram_cell_num_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer_in,
    input sram_read_to_dram_first_in,
    input sram_dequeue_dram_in,
    output sram_dequeue_out,
    output [CELL_NUM_WIDTH-1:0] sram_dequeue_cell_num_out,
    output [PORT_WIDTH-1:0] sram_dequeue_port_out,
    // sram read data
    output sram_read_to_tx_out,
    output sram_read_to_dram_out,
    output [CELL_DATA_WIDTH-1:0] sram_read_data_out,
    output [PORT_WIDTH-1:0] sram_read_port_out,
    output [READ_META_WIDTH-1:0] sram_read_meta_out,
    input sram_read_to_tx_rd_out,
    input sram_read_to_dram_rd_out,
    // credits
    output increase_sram_read_to_dram_credit,
    output increase_sram_read_to_tx_credit,
    // start signal
    output reg running,
    // debug
    output [SRAM_ADDR_WIDTH-1:0] d_sram_write_addr,
    output [SRAM_ADDR_WIDTH-1:0] d_last_free_addr
);

    // reset tree
    // (* keep = "true" *) reg rst_sram_enqueue_n = 0;
    // (* keep = "true" *) reg rst_sram_dequeue_n = 0;
    // (* keep = "true" *) reg rst_on_chip_buffer_n = 0;
    // (* keep = "true" *) reg rst_sram_distribution_n = 0;
    // (* keep = "true" *) reg rst_int_n = 0;

    // always @(posedge clk) begin
    //     rst_sram_enqueue_n <= #TCQ rst_n;
    //     rst_sram_dequeue_n <= #TCQ rst_n;
    //     rst_on_chip_buffer_n <= #TCQ rst_n;
    //     rst_sram_distribution_n <= #TCQ rst_n;
    //     rst_int_n <= #TCQ rst_n;
    // end

    // sram write
    wire [CELL_DATA_WIDTH-1:0] cell_write_to_sram;
    wire [SRAM_ADDR_WIDTH-1:0] sram_write_addr;

    // sram read
    wire sram_read_first;
    wire [SRAM_ADDR_WIDTH-1:0] sram_read_addr;
    wire [CELL_DATA_WIDTH-1:0] sram_read_data;
    wire sram_read_rd;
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
    assign sram_read_en = (sram_read_to_dram | sram_read_to_tx) & sram_read_rd;
    assign sram_dequeue_out = sram_dequeue & sram_read_rd;

    // start signal
    wire sram_enqueue_running;
    wire sram_dequeue_running;
    wire sram_data_distribution_running;
    wire on_chip_buffer_running;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        // if (~rst_int_n) begin
        //     internal_running <= #TCQ 0;
        // end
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
        // if (~rst_int_n) begin
        //     sram_read_to_tx_in_reg <= #TCQ 0;
        //     sram_read_to_dram_in_reg <= #TCQ 0;
        // end
        else begin
            if (sram_read_rd) begin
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
        .free_sram_cells(free_sram_cells),
        .sram_voq_len(sram_voq_len),
        // start signal
        .running(sram_enqueue_running)
    );

    sram_dequeue #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .TCQ(TCQ)
    ) sram_dequeue_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram dequeue
        .sram_read_to_tx_in(sram_read_to_tx_in),
        .sram_dequeue_tx_port_in(sram_dequeue_tx_port_in),
        .sram_dequeue_tx_cell_num_in(sram_dequeue_tx_cell_num_in),
        .sram_dequeue_tx_start_buffer_in(sram_dequeue_tx_start_buffer_in),
        .sram_dequeue_tx_prefetch_buffer_in(sram_dequeue_tx_prefetch_buffer_in),
        .sram_dequeue_tx_cell_id_in(sram_dequeue_tx_cell_id_in),
        .sram_read_to_tx_first_in(sram_read_to_tx_first_in),
        .sram_dequeue_tx_in(sram_dequeue_tx_in),
        .sram_read_to_dram_in(sram_read_to_dram_in),
        .sram_dequeue_dram_port_in(sram_dequeue_dram_port_in),
        .sram_dequeue_dram_cell_num_in(sram_dequeue_dram_cell_num_in),
        .sram_dequeue_dram_start_buffer_in(sram_dequeue_dram_start_buffer_in),
        .sram_read_to_dram_first_in(sram_read_to_dram_first_in),
        .sram_dequeue_dram_in(sram_dequeue_dram_in),
        // sram read req
        .sram_dequeue(sram_dequeue),
        .sram_dequeue_port_out(sram_dequeue_port_out),
        .sram_dequeue_cell_num_out(sram_dequeue_cell_num_out),
        .sram_dequeue_prefetch_buffer_out(sram_read_prefetch_addr),
        .sram_dequeue_cell_id_out(sram_read_cell_id),
        .sram_read_to_dram_out(sram_read_to_dram),
        .sram_read_to_tx_out(sram_read_to_tx),
        .sram_read_addr(sram_read_addr),
        .sram_read_first(sram_read_first),
        .sram_read_rd(sram_read_rd),
        // credits
        .increase_sram_read_to_tx_credit(increase_sram_read_to_tx_credit),
        .increase_sram_read_to_dram_credit(increase_sram_read_to_dram_credit),
        // start signal
        .running(sram_dequeue_running)
    );

    sram_data_distribution #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .TCQ(TCQ)
    ) sram_data_distribution_i (
        .clk(clk),
        .rst_n(rst_n),
        .sram_read_rd(sram_read_rd),
        .sram_read_data_in(sram_read_data),
        .sram_read_port_in(sram_read_port_in_reg),
        .sram_read_meta_in(sram_read_meta_in_reg),
        .sram_read_to_dram_in(sram_read_to_dram_in_reg),
        .sram_read_to_tx_in(sram_read_to_tx_in_reg),
        .sram_read_data_out(sram_read_data_out),
        .sram_read_port_out(sram_read_port_out),
        .sram_read_meta_out(sram_read_meta_out),
        .sram_read_to_dram_out(sram_read_to_dram_out),
        .sram_read_to_tx_out(sram_read_to_tx_out),
        .sram_read_to_dram_rd_out(sram_read_to_dram_rd_out),
        .sram_read_to_tx_rd_out(sram_read_to_tx_rd_out),
        .running(sram_data_distribution_running)
    );

    on_chip_buffer #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .TCQ(TCQ)
    ) on_chip_buffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .rd_en(sram_read_en),
        .r_addr(sram_read_addr),
        .r_data(sram_read_data),
        .wr_en(sram_write_en),
        .w_addr(sram_write_addr),
        .w_data(cell_write_to_sram),
        .next_free_addr(sram_write_addr),
        .alloc_en(sram_write_en),
        .return_addr(sram_read_addr),
        .free_en(sram_read_en),
        .next_allocated_addr(sram_next_allocated_addr),
        .cell_read_first(sram_read_first),
        .running(on_chip_buffer_running),
        // debug
        .d_last_free_addr(d_last_free_addr)
    );

endmodule