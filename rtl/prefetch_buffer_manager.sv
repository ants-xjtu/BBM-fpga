`timescale 1ns / 1ps

module prefetch_buffer_manager #(
    parameter PD_WIDTH = 32,
    parameter CELL_DATA_WIDTH = 4096,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter PORT_TX_FIFO_DEPTH = 32,
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter READ_DATA_FIFO_DEPTH = 64,
    parameter PD_CELL_NUM = 4,
    parameter string PORT_RATE = "100G",
    parameter WBUFFER_ADDR_WIDTH = 8,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH,
    parameter TCQ = 1
)(
    // debug
    output d_cell_write_en,
    output [PREFETCH_ADDR_WIDTH-1:0] d_cell_write_addr,
    output d_cell_read_en,
    output [PREFETCH_ADDR_WIDTH-1:0] d_cell_read_addr,
    output [PREFETCH_ADDR_WIDTH-1:0] d_cell_next_read_addr,
    output d_cell_rdy_map,
    output reg d_update_map,
    output [31:0] d_dram_read_req_cnt,
    output [31:0] d_dram_read_data_cnt,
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
    output [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer,
    output [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer,
    output sram_read_to_tx_first,
    output sram_dequeue_tx,
    // dram read
    output dram_read_en,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket,
    output [PORT_WIDTH-1:0] dram_dequeue_port,
    output [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer,
    output [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer,
    // credit
    output increase_cell_tx_fifo_credit,
    output reg increase_egress_buffer_credit [0:PORT_NUM-1],
    // stat
    output [$clog2(PORT_TX_FIFO_DEPTH):0] prefetch_pd_num [0:PORT_NUM-1],
    // start signal
    output reg running // need reset
    );

    localparam PREFETCH_BUFFER_SIZE = 1 << PREFETCH_ADDR_WIDTH; // number of cells in prefetch buffer

    // internal reg
    // need reset
    reg port_tx_in;
    reg cell_read_en_r1;
    reg cell_read_en_r2;
    reg cell_write_en_reg;
    reg cell_read_valid;
    reg cell_rdy_map [0:PREFETCH_BUFFER_SIZE-1];
    
    reg [31:0] dram_read_req_cnt_reg;
    reg [31:0] dram_read_data_cnt_reg;
    // do not need reset
    reg [PREFETCH_ADDR_WIDTH-1:0] cell_read_addr_r1 = 0;
    reg [PREFETCH_ADDR_WIDTH-1:0] cell_read_addr_r2 = 0;
    reg [PREFETCH_ADDR_WIDTH-1:0] cell_write_addr_reg = 0;
    reg [CELL_DATA_WIDTH-1:0] cell_write_data_reg = 0;

    // port tx pd dequeue
    wire [PD_WIDTH-1:0] pd_tx_enqueued;
    wire [PORT_WIDTH-1:0] pd_tx_enqueue_port;
    wire pd_tx_enqueue;

    // prefetch buffer alloc
    wire [PREFETCH_ADDR_WIDTH-1:0] next_free_prefetch_addr;
    wire alloc_prefetch;

    // prefetch buffer free
    wire [PREFETCH_ADDR_WIDTH-1:0] next_allocated_prefetch_addr;

    // cell write to prefetch buffer
    wire [CELL_DATA_WIDTH-1:0] cell_write_data;
    wire [SRAM_READ_META_WIDTH-1:0] cell_write_meta;
    wire cell_write_en;
    wire [PREFETCH_ADDR_WIDTH-1:0] cell_write_addr;

    assign cell_write_addr = cell_write_meta[PREFETCH_ADDR_WIDTH-1:0];

    // cell read from prefetch buffer
    wire [CELL_DATA_WIDTH-1:0] cell_read_data;
    // Retain the payload RAM without adding latency to the TX scheduler.
    (* DONT_TOUCH = "TRUE" *)
    reg [CELL_DATA_WIDTH-1:0] cell_read_data_reg;
    
    wire cell_tx_en;
    wire [PREFETCH_ADDR_WIDTH-1:0] cell_read_addr;

    integer i;

    always @(posedge clk) begin
        cell_read_data_reg <= #TCQ cell_read_data;
    end

    // debug
    always @(posedge clk) begin
        if (~rst_n) begin
            dram_read_req_cnt_reg <= #TCQ 0;
            dram_read_data_cnt_reg <= #TCQ 0;
        end
        else begin
            if (dram_read_en) begin
                dram_read_req_cnt_reg <= #TCQ dram_read_req_cnt_reg + 1;
            end

            if (dram_read_to_tx_in && dram_read_to_tx_rd_in) begin
                dram_read_data_cnt_reg <= #TCQ dram_read_data_cnt_reg + 1;
            end
        end
    end
    assign d_dram_read_req_cnt = dram_read_req_cnt_reg;
    assign d_dram_read_data_cnt = dram_read_data_cnt_reg;

    // credit
    always @(*) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                increase_egress_buffer_credit[i] <= #TCQ 0;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (i == port_tx) begin
                    increase_egress_buffer_credit[i] <= cell_tx;
                end
                else begin
                    increase_egress_buffer_credit[i] <= 0;
                end
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            cell_read_en_r1 <= #TCQ 0;
        end
        else begin
            if (cell_tx_en) begin
                cell_read_en_r1 <= #TCQ 1;
                cell_read_addr_r1 <= #TCQ cell_read_addr;
            end
            else begin
                cell_read_en_r1 <= #TCQ 0;               
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            cell_read_en_r2 <= #TCQ 0;
        end
        else begin
            if (cell_read_en_r1 && cell_rdy_map[cell_read_addr_r1]) begin
                cell_read_en_r2 <= #TCQ 1;
                cell_read_addr_r2 <= #TCQ cell_read_addr_r1;
            end
            else begin
                cell_read_en_r2 <= #TCQ 0;
            end
        end
    end

    // cell rdy map update
    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PREFETCH_BUFFER_SIZE; i++) begin
                cell_rdy_map[i] <= #TCQ 0;
            end
        end
        else begin
            if (cell_write_en_reg) begin
                cell_rdy_map[cell_write_addr_reg] <= #TCQ 1;
                d_update_map <= 1;
            end
            else begin
                d_update_map <= 0;
            end

            if (cell_read_en_r2) begin
                cell_rdy_map[cell_read_addr_r2] <= #TCQ 0;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            cell_write_en_reg <= #TCQ 0;
        end
        else begin
            cell_write_data_reg <= #TCQ cell_write_data;
            if (cell_write_en) begin
                cell_write_en_reg <= #TCQ 1;
                cell_write_addr_reg <= #TCQ cell_write_addr;
            end
            else begin
                cell_write_en_reg <= #TCQ 0;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            port_tx_in <= #TCQ 0;
        end
        else begin
            port_tx_in <= #TCQ cell_read_en_r2;
        end
    end

    // start signal
    wire port_tx_dequeue_running;
    wire prefetch_buffer_enqueue_running;
    wire prefetch_buffer_running;
    wire port_tx_queue_manager_running;
    wire port_tx_scheduler_running;

    // debug
    assign d_cell_write_en = cell_write_en_reg;
    assign d_cell_write_addr = cell_write_addr_reg;
    assign d_cell_read_en = cell_read_en_r1;
    assign d_cell_read_addr = cell_read_addr_r1;
    assign d_cell_next_read_addr = next_allocated_prefetch_addr;
    assign d_cell_rdy_map = cell_rdy_map[cell_read_addr_r1];

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ port_tx_dequeue_running &
                prefetch_buffer_enqueue_running &
                prefetch_buffer_running &
                port_tx_queue_manager_running &
                port_tx_scheduler_running;
        end
    end

    // port tx queue manager
    wire [PD_WIDTH-1:0] pd_tx_dequeued [0:PORT_NUM-1];
    wire pd_tx_dequeue [0:PORT_NUM-1];
    wire pd_tx_dequeue_rd [0:PORT_NUM-1];

    port_tx_dequeue #(
        .PD_WIDTH(PD_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .TCQ(TCQ)
    ) port_tx_dequeue_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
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
        .sram_dequeue_tx_start_buffer(sram_dequeue_tx_start_buffer),
        .sram_dequeue_tx_prefetch_buffer(sram_dequeue_tx_prefetch_buffer),
        .sram_read_to_tx_first(sram_read_to_tx_first),
        .sram_dequeue_tx(sram_dequeue_tx),
        // dram read
        .dram_read_en(dram_read_en),
        .dram_dequeue_bucket(dram_dequeue_bucket),
        .dram_dequeue_port(dram_dequeue_port),
        .dram_dequeue_prefetch_buffer(dram_dequeue_prefetch_buffer),
        .dram_dequeue_wbuffer(dram_dequeue_wbuffer),
        // prefetch buffer alloc port
        .next_prefetch_addr(next_free_prefetch_addr),
        .alloc_prefetch(alloc_prefetch),
        // start signal
        .running(port_tx_dequeue_running)
    );

    prefetch_buffer_enqueue #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .TCQ(TCQ)
    ) prefetch_buffer_enqueue_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // cell from sram
        .sram_read_data_in(sram_read_data_in),
        .sram_read_meta_in(sram_read_meta_in),
        .sram_read_to_tx_in(sram_read_to_tx_in),
        .sram_read_to_tx_rd_in(sram_read_to_tx_rd_in),
        // cell from dram
        .dram_read_data_in(dram_read_data_in),
        .dram_read_meta_in(dram_read_meta_in),
        .dram_read_to_tx_in(dram_read_to_tx_in),
        .dram_read_to_tx_rd_in(dram_read_to_tx_rd_in),
        // cell out
        .read_data_out(cell_write_data),
        .read_meta_out(cell_write_meta),
        .read_to_tx_out(cell_write_en),
        .read_to_tx_rd_out(1'b1),
        // credit
        .increase_cell_tx_fifo_credit(increase_cell_tx_fifo_credit),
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
        .rst_n(rst_n),
        // pd in
        .pd_in(pd_tx_enqueued),
        .pd_valid_in(pd_tx_enqueue),
        .pd_port_in(pd_tx_enqueue_port),
        // pd out
        .pd_out(pd_tx_dequeued),
        .pd_valid_out(pd_tx_dequeue),
        .pd_rd_out(pd_tx_dequeue_rd),
        // stat
        .prefetch_pd_num(prefetch_pd_num),
        // start signal
        .running(port_tx_queue_manager_running)
    );

    port_tx_scheduler #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PORT_RATE(PORT_RATE),
        .TCQ(TCQ)
    ) port_tx_scheduler_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pd in
        .pd_in(pd_tx_dequeued),
        .pd_valid_in(pd_tx_dequeue),
        .pd_rd_in(pd_tx_dequeue_rd),
        // cell in
        .port_tx_in(port_tx_in),
        .next_prefetch_addr(next_allocated_prefetch_addr),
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
        .rst_n(rst_n),
        .rd_en(cell_read_en_r2),
        .r_addr(cell_read_addr_r2),
        .r_data(cell_read_data),
        .wr_en(cell_write_en_reg),
        .w_addr(cell_write_addr_reg),
        .w_data(cell_write_data_reg),
        .next_free_addr(next_free_prefetch_addr),
        .alloc_en(alloc_prefetch),
        .return_addr(cell_read_addr_r2),
        .free_en(cell_read_en_r2),
        .next_allocated_addr(next_allocated_prefetch_addr),
        // start signal
        .running(prefetch_buffer_running)
    );

endmodule
