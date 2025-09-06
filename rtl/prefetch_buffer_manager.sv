`timescale 1ns / 1ps

module prefetch_buffer_manager #(
    parameter PD_WIDTH = 40,
    parameter CELL_DATA_WIDTH = 4096,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter DRAM_BUCKET_ADDR_WIDTH = 16,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter CELL_ID_WIDTH = 64,
    parameter PORT_TX_FIFO_DEPTH = 64,
    parameter PORT_NUM = 4,
    parameter PORT_WIDTH = 4,
    parameter CELL_NUM_WIDTH = 5,
    parameter READ_DATA_FIFO_DEPTH = 32,
    parameter PACKED_CELL_NUM = 30,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // pd in
    input [PD_WIDTH-1:0] pd_in,
    input pd_valid_in,
    output pd_rd,
    // pd out
    output pd_tx,
    output [PORT_WIDTH-1:0] port_tx,
    output cell_tx,
    // cell in
    input [CELL_DATA_WIDTH-1:0] sram_read_data_in,
    input [SRAM_READ_META_WIDTH-1:0] sram_read_meta_in,
    input sram_read_to_tx_in,
    output sram_read_to_tx_rd_in,
    input [CELL_DATA_WIDTH-1:0] dram_read_data_in,
    input [SRAM_READ_META_WIDTH-1:0] dram_read_meta_in,
    input dram_read_to_tx_in,
    output dram_read_to_tx_rd_in,
    // sram read
    output sram_read_to_tx,
    output [PORT_WIDTH-1:0] sram_dequeue_tx_port,
    output [CELL_NUM_WIDTH-1:0] sram_dequeue_tx_cell_num,
    output [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer,
    output [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer,
    output [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id,
    output sram_read_to_tx_first,
    output sram_dequeue_tx,
    // dram read
    output dram_read_en,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket,
    output [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer,
    output [PORT_WIDTH-1:0] dram_dequeue_port,
    output [CELL_NUM_WIDTH-1:0] dram_dequeue_cell_num,
    output [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_addr,
    output [CELL_ID_WIDTH-1:0] dram_dequeue_cell_id,
    // start signal
    output running
    // debug
    // output d_cell_write_prefetch_en,
    // output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_write_prefetch_addr,
    // output [CELL_DATA_WIDTH-1:0] d_cell_write_prefetch_data,
    // output d_cell_read_prefetch_en,
    // output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_read_prefetch_addr,
    // output [CELL_DATA_WIDTH-1:0] d_cell_read_prefetch_data,
    // output [PD_WIDTH-1:0] d_pd_prefetch,
    // output d_pd_prefetch_valid,
    // output [PORT_WIDTH-1:0] d_pd_prefetch_port,
    // output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_next_prefetch_addr,
    // output d_egp_cell_data_valid [0:PORT_NUM-1],
    // output d_egp_cell_next_read_addr_valid [0:PORT_NUM-1],
    // output [CELL_DATA_WIDTH-1:0] d_egp_cell_read_data [0:PORT_NUM-1],
    // output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_egp_cell_next_read_addr [0:PORT_NUM-1],
    // output [255:0] d_cell_rdy_map,
    // output d_alloc_prefetch,
    // output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_last_free_addr,
    // output d_egp_cell_valid_out [0:PORT_NUM-1],
    // output d_egp_pd_valid_out [0:PORT_NUM-1],
    // output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_egp_cell_head [0:PORT_NUM-1],
    // output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_egp_cell_tail [0:PORT_NUM-1],
    // output d_egp_addr_valid [0:PORT_NUM-1],
    // output [1:0] d_egp_state [0:PORT_NUM-1],
    // output [PORT_WIDTH-1:0] d_egp_cnt [0:PORT_NUM-1],
    // output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_egp_cell_read_addr [0:PORT_NUM-1],
    // output d_egp_cell_read_en [0:PORT_NUM-1],
    // output [PORT_WIDTH-1:0] d_port_en,
    // output [PORT_WIDTH-1:0] d_port_enabled,
    // output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_next_alloc_prefetch_addr
    );

    localparam PREFETCH_BUFFER_SIZE = 1 << PREFETCH_ADDR_WIDTH; // number of cells in prefetch buffer

    // reset tree
    (* keep = "true" *) reg rst_port_tx_dequeue_r1_n = 0;
    (* keep = "true" *) reg rst_port_tx_dequeue_r2_n = 0;

    (* keep = "true" *) reg rst_prefetch_buffer_enqueue_r1_n = 0;
    (* keep = "true" *) reg rst_prefetch_buffer_enqueue_r2_n = 0;

    (* keep = "true" *) reg rst_port_tx_scheduler_r1_n = 0;
    (* keep = "true" *) reg rst_port_tx_scheduler_r2_n = 0;

    (* keep = "true" *) reg rst_prefetch_buffer_r1_n = 0;
    (* keep = "true" *) reg rst_prefetch_buffer_r2_n = 0;

    (* keep = "true" *) reg rst_port_tx_queue_manager_n = 0;

    (* keep = "true" *) reg rst_int_r1_n = 0;
    (* keep = "true" *) reg rst_int_r2_n = 0;

    always @(posedge clk) begin
        rst_port_tx_dequeue_r1_n <= #TCQ rst_n;
        rst_port_tx_dequeue_r2_n <= #TCQ rst_port_tx_dequeue_r1_n;
    end

    always @(posedge clk) begin
        rst_prefetch_buffer_enqueue_r1_n <= #TCQ rst_n;
        rst_prefetch_buffer_enqueue_r2_n <= #TCQ rst_prefetch_buffer_enqueue_r1_n;
    end

    always @(posedge clk) begin
        rst_port_tx_scheduler_r1_n <= #TCQ rst_n;
        rst_port_tx_scheduler_r2_n <= #TCQ rst_port_tx_scheduler_r1_n;
    end

    always @(posedge clk) begin
        rst_prefetch_buffer_r1_n <= #TCQ rst_n;
        rst_prefetch_buffer_r2_n <= #TCQ rst_prefetch_buffer_r1_n;
    end

    always @(posedge clk) begin
        rst_port_tx_queue_manager_n <= #TCQ rst_n;
    end

    // port tx pd dequeue
    wire [PD_WIDTH-1:0] pd_tx_enqueued;
    wire [PORT_WIDTH-1:0] pd_tx_enqueue_port;
    wire pd_tx_enqueue;

    // prefetch buffer alloc
    wire [PREFETCH_ADDR_WIDTH-1:0] next_free_prefetch_addr;
    wire alloc_prefetch;

    // prefetch buffer free
    wire [PREFETCH_ADDR_WIDTH-1:0] next_allocated_prefetch_addr;
    wire free_prefetch;
    reg [PREFETCH_ADDR_WIDTH-1:0] next_allocated_prefetch_addr_r1 = 0;

    // cell write to prefetch buffer
    wire [CELL_DATA_WIDTH-1:0] cell_write_data;
    wire [SRAM_READ_META_WIDTH-1:0] cell_write_meta;
    wire cell_write_en;
    wire [PREFETCH_ADDR_WIDTH-1:0] cell_write_addr;

    assign cell_write_addr = cell_write_meta[SRAM_READ_META_WIDTH-1:CELL_ID_WIDTH];

    // cell read from prefetch buffer
    wire [CELL_DATA_WIDTH-1:0] cell_read_data;
    reg cell_read_en = 0;
    wire cell_tx_en;
    wire [PREFETCH_ADDR_WIDTH-1:0] cell_read_addr;
    reg [PREFETCH_ADDR_WIDTH-1:0] cell_read_addr_r1 = 0;
    reg port_tx_in = 0;

    // cell rdy map
    reg [PREFETCH_BUFFER_SIZE-1:0] cell_rdy_map = 0;

    // cell read reg
    always @(posedge clk) begin
        if (~rst_int_r2_n) begin
            cell_read_en <= #TCQ 0;
        end
        else begin
            if (cell_tx_en && cell_rdy_map[cell_read_addr]) begin
                cell_read_en <= #TCQ 1;
                cell_read_addr_r1 <= #TCQ cell_read_addr;
            end
            else begin
                cell_read_en <= #TCQ 0;
                cell_read_addr_r1 <= #TCQ 0;                 
            end
        end
    end

    // cell rdy map update
    always @(posedge clk) begin
        if (~rst_int_r2_n) begin
            cell_rdy_map <= #TCQ 0;
        end
        else begin
            if (cell_read_en) begin
                cell_rdy_map[cell_read_addr_r1] <= #TCQ 0;
            end
            if (cell_write_en) begin
                cell_rdy_map[cell_write_addr] <= #TCQ 1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_int_r2_n) begin
            port_tx_in <= #TCQ 0;
        end
        else begin
            next_allocated_prefetch_addr_r1 <= #TCQ next_allocated_prefetch_addr;
            port_tx_in <= #TCQ cell_read_en;
        end
    end

    // start signal
    reg internal_running = 0;
    wire port_tx_dequeue_running;
    wire prefetch_buffer_enqueue_running;
    wire prefetch_buffer_running;
    wire port_tx_queue_manager_running;
    wire port_tx_scheduler_running;

    assign running = internal_running &
        port_tx_dequeue_running &
        prefetch_buffer_enqueue_running &
        prefetch_buffer_running &
        port_tx_queue_manager_running &
        port_tx_scheduler_running;

    always @(posedge clk) begin
        if (~rst_int_r2_n) begin
            internal_running <= #TCQ 0;
        end
        else begin
            internal_running <= #TCQ 1;
        end
    end

    // port tx queue manager
    wire [PD_WIDTH-1:0] pd_tx_dequeued [0:PORT_NUM-1];
    wire pd_tx_dequeue [0:PORT_NUM-1];
    wire pd_tx_dequeue_rd [0:PORT_NUM-1];

    assign free_prefetch = cell_read_en;

    port_tx_dequeue #(
        .PD_WIDTH(PD_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .TCQ(TCQ)
    ) port_tx_dequeue_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_port_tx_dequeue_r2_n),
        // pd in
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd(pd_rd),
        // pd out
        .pd_out(pd_tx_enqueued),
        .pd_valid_out(pd_tx_enqueue),
        .pd_port(pd_tx_enqueue_port),
        // sram read
        .sram_read_to_tx(sram_read_to_tx),
        .sram_dequeue_tx_port(sram_dequeue_tx_port),
        .sram_dequeue_tx_cell_num(sram_dequeue_tx_cell_num),
        .sram_dequeue_tx_start_buffer(sram_dequeue_tx_start_buffer),
        .sram_dequeue_tx_prefetch_buffer(sram_dequeue_tx_prefetch_buffer),
        .sram_dequeue_tx_cell_id(sram_dequeue_tx_cell_id),
        .sram_read_to_tx_first(sram_read_to_tx_first),
        .sram_dequeue_tx(sram_dequeue_tx),
        // dram read
        .dram_read_en(dram_read_en),
        .dram_dequeue_bucket(dram_dequeue_bucket),
        .dram_dequeue_wbuffer(dram_dequeue_wbuffer),
        .dram_dequeue_port(dram_dequeue_port),
        .dram_dequeue_cell_num(dram_dequeue_cell_num),
        .dram_dequeue_prefetch_addr(dram_dequeue_prefetch_addr),
        .dram_dequeue_cell_id(dram_dequeue_cell_id),
        // prefetch buffer alloc port
        .next_prefetch_addr(next_free_prefetch_addr),
        .alloc_prefetch(alloc_prefetch),
        // start signal
        .running(port_tx_dequeue_running)
    );

    prefetch_buffer_enqueue #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .TCQ(TCQ)
    ) prefetch_buffer_enqueue_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_prefetch_buffer_enqueue_r2_n),
        // cell from sram
        .sram_read_data_in(sram_read_data_in),
        .sram_read_meta_in(sram_read_meta_in),
        .sram_read_to_tx_in(sram_read_to_tx_in),
        .sram_read_to_tx_rd_in(sram_read_to_tx_rd_in),
        // cell from dram
        .dram_read_data_in(dram_read_data_in),
        .dram_read_meta_in(dram_read_meta_in),
        .dram_read_to_tx_in(dram_read_to_tx_in),
        .dram_read_to_tx_rd_in(dram_read_to_tx_in),
        // cell out
        .read_data_out(cell_write_data),
        .read_meta_out(cell_write_meta),
        .read_to_tx_out(cell_write_en),
        .read_to_tx_rd_out(1'b1),
        // start signal
        .running(prefetch_buffer_enqueue_running)
    );

    port_tx_queue_manager #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_TX_FIFO_DEPTH(PORT_TX_FIFO_DEPTH),
        .TCQ(TCQ)
    ) port_tx_queue_manager_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_port_tx_queue_manager_n),
        // pd in
        .pd_in(pd_tx_enqueued),
        .pd_valid_in(pd_tx_enqueue),
        .pd_port_in(pd_tx_enqueue_port),
        // pd out
        .pd_out(pd_tx_dequeued),
        .pd_valid_out(pd_tx_dequeue),
        .pd_rd_out(pd_tx_dequeue_rd),
        // start signal
        .running(port_tx_queue_manager_running)
    );

    port_tx_scheduler #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .PORT_RATE("100G"),
        .TCQ(TCQ)
    ) port_tx_scheduler_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_port_tx_scheduler_r2_n),
        // pd in
        .pd_in(pd_tx_dequeued),
        .pd_valid_in(pd_tx_dequeue),
        .pd_rd_in(pd_tx_dequeue_rd),
        // cell in
        .port_tx_in(port_tx_in),
        .next_prefetch_addr(next_allocated_prefetch_addr_r1),
        // cell read
        .cell_tx_en(cell_tx_en),
        .cell_read_prefetch_addr(cell_read_addr),
        // pd out
        .pd_tx(pd_tx),
        .cell_tx(cell_tx),
        .port_tx(port_tx),
        // start signal
        .running(port_tx_scheduler_running)
    );

    prefetch_buffer #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .TCQ(TCQ)
    ) prefetch_buffer_i (
        .clk(clk),
        .rst_n(rst_prefetch_buffer_r2_n),
        .rd_en(cell_read_en),
        .r_addr(cell_read_addr_r1),
        .r_data(cell_read_data),
        .wr_en(cell_write_en),
        .w_addr(cell_write_addr),
        .w_data(cell_read_data),
        .next_free_addr(next_free_prefetch_addr),
        .alloc_en(alloc_prefetch),
        .return_addr(cell_read_addr_r1),
        .free_en(free_prefetch),
        .next_allocated_addr(next_allocated_prefetch_addr),
        // start signal
        .running(prefetch_buffer_running)
    );

endmodule
