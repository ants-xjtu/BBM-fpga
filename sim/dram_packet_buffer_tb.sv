`timescale 1ns / 1ps

module dram_packet_buffer_tb (

);

    parameter CELL_DATA_WIDTH = 8;
    parameter CELL_NUM_WIDTH = 5;
    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter DRAM_BUCKET_ADDR_WIDTH = 4;
    parameter WBUFFER_ADDR_WIDTH = 4;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter REQ_TYPE_WIDTH = 1;
    parameter PREFETCH_ADDR_WIDTH = 8;
    parameter CELL_ID_WIDTH = 8;
    parameter RBUFFER_FIFO_DEPTH = 8;
    parameter DRAM_READ_REQ_FIFO_DEPTH = 32;
    parameter PACKED_CELL_NUM = 6;
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH;
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;
    localparam DRAM_READ_META_WIDTH = SRAM_READ_META_WIDTH + DRAM_BUCKET_ADDR_WIDTH;
    
    // clock and reset
    reg clk;
    reg rst_n;
    // dram write
    reg dram_write_en;
    reg [CELL_DATA_WIDTH-1:0] cell_sram_to_dram;
    reg [PORT_WIDTH-1:0] cell_sram_to_dram_port;
    // dram enqueue
    wire dram_enqueue;
    wire [PORT_WIDTH-1:0] dram_enqueue_port;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket;
    // dram dequeue
    reg dram_read_en;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket;
    reg [PORT_WIDTH-1:0] dram_dequeue_port;
    reg [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer;
    reg [CELL_ID_WIDTH-1:0] dram_dequeue_cell_id;
    wire dram_dequeue;
    // dram read data out
    wire [CELL_DATA_WIDTH-1:0] dram_read_data_out;
    wire [SRAM_READ_META_WIDTH-1:0] read_meta_out;
    wire dram_read_to_tx;
    reg dram_read_to_tx_rd;
    // interface of dram
    wire [CELL_DATA_WIDTH-1:0] wdata_out;
    wire wdata_valid_out;
    reg wdata_rd_out;
    wire [REQ_WIDTH-1:0] req_out;
    wire req_valid_out;
    reg req_rd_out;
    reg [CELL_DATA_WIDTH-1:0] rdata_in;
    reg rdata_valid_in;
    wire rdata_rd_in;
    // credits
    wire increase_wbuffer_credit;
    wire increase_dram_voq_credit [0:PORT_NUM-1];
    // start signal
    wire running;

    // debug
    wire d_dram_enqueue_running;
    wire d_dram_dequeue_running;
    wire d_dram_control_running;
    wire d_dram_bucket_list_running;
    wire d_dram_bucket_ref_cnt_running;
    wire d_dram_load_balance_running;

    reg req_type;
    reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_addr;

    assign {req_addr, req_type} = req_out;

    dram_packet_buffer #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .RBUFFER_FIFO_DEPTH(RBUFFER_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // dram write
        .dram_write_en(dram_write_en),
        .cell_sram_to_dram(cell_sram_to_dram),
        .cell_sram_to_dram_port(cell_sram_to_dram_port),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        // dram dequeue
        .dram_read_en(dram_read_en),
        .dram_dequeue_bucket(dram_dequeue_bucket),
        .dram_dequeue_port(dram_dequeue_port),
        .dram_dequeue_prefetch_buffer(dram_dequeue_prefetch_buffer),
        .dram_dequeue_cell_id(dram_dequeue_cell_id),
        .dram_dequeue(dram_dequeue),
        // dram read data out
        .dram_read_data_out(dram_read_data_out),
        .read_meta_out(read_meta_out),
        .dram_read_to_tx(dram_read_to_tx),
        .dram_read_to_tx_rd(dram_read_to_tx_rd),
        // interface of dram
        .wdata_out(wdata_out),
        .wdata_valid_out(wdata_valid_out),
        .wdata_rd_out(wdata_rd_out),
        .req_out(req_out),
        .req_valid_out(req_valid_out),
        .req_rd_out(req_rd_out),
        .rdata_in(rdata_in),
        .rdata_valid_in(rdata_valid_in),
        .rdata_rd_in(rdata_rd_in),
        // credits
        .increase_wbuffer_credit(increase_wbuffer_credit),
        .increase_dram_voq_credit(increase_dram_voq_credit),
        // start signal
        .running(running)
        // debug
        // .d_dram_enqueue_running(d_dram_enqueue_running),
        // .d_dram_dequeue_running(d_dram_dequeue_running),
        // .d_dram_control_running(d_dram_control_running),
        // .d_dram_bucket_list_running(d_dram_bucket_list_running),
        // .d_dram_bucket_ref_cnt_running(d_dram_bucket_ref_cnt_running),
        // .d_dram_load_balance_running(d_dram_load_balance_running)
    );

    always @(posedge clk) begin
        if (~rst_n) begin
            cell_sram_to_dram <= 100;
        end
        else begin
            cell_sram_to_dram <= cell_sram_to_dram + 1;
        end
    end

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("dram_packet_buffer_tb.vcd");
        $dumpvars(0, dram_packet_buffer_tb);
    end

    initial begin
        rst_n = 0;
        dram_write_en = 0;
        dram_read_en = 0;
        dram_read_to_tx_rd = 1;
        
        req_rd_out = 0;
        wdata_rd_out = 0;
        rdata_valid_in = 0;

        #11;
        rst_n = 1;
        req_rd_out = 1;
        wdata_rd_out = 1;

        #200;
        fork
            // dram enqueue
            begin
                repeat (PACKED_CELL_NUM) begin
                    dram_write_en = 1;
                    cell_sram_to_dram_port = 1;
                    #10;
                end
                dram_write_en = 0;
                #30;
                repeat (2*PACKED_CELL_NUM) begin
                    dram_write_en = 1;
                    cell_sram_to_dram_port = 3;
                    #10;
                end
                dram_write_en = 0;
            end

            // dram dequeue
            begin
                #100;
                dram_read_en = 1;
                dram_dequeue_bucket = 0;
                dram_dequeue_port = 1;
                dram_dequeue_prefetch_buffer = 0;
                dram_dequeue_cell_id = 0;
                #10;
                repeat (PACKED_CELL_NUM-1) begin
                    dram_read_en = 1;
                    dram_dequeue_bucket = 0;
                    dram_dequeue_port = 1;
                    dram_dequeue_prefetch_buffer += 1;
                    dram_dequeue_cell_id += 1;
                    #10;
                end
                dram_read_en = 0;
                #30;
                repeat (PACKED_CELL_NUM) begin
                    dram_read_en = 1;
                    dram_dequeue_bucket = 1;
                    dram_dequeue_port = 2;
                    dram_dequeue_prefetch_buffer += 1;
                    dram_dequeue_cell_id += 1;
                    #10;
                end
                repeat (PACKED_CELL_NUM) begin
                    dram_read_en = 1;
                    dram_dequeue_bucket = 2;
                    dram_dequeue_port = 2;
                    dram_dequeue_prefetch_buffer += 1;
                    dram_dequeue_cell_id += 1;
                    #10;
                end
                dram_read_en = 0;
            end

            // rdata
            begin
                #200;
                rdata_in = 100;
                repeat (PACKED_CELL_NUM) begin
                    rdata_in += 1;
                    rdata_valid_in = 1;
                    #10;
                    rdata_valid_in = 0;
                    #10;
                end
                #70;
                repeat (6) begin
                    rdata_valid_in = 1;
                    rdata_in += 1;
                    #10;
                    rdata_valid_in = 0;
                    #10;
                end
            end

            begin
                #430
                repeat (6) begin
                    dram_read_to_tx_rd = 0;
                    #10;
                    dram_read_to_tx_rd = 1;
                    #20;
                end
            end

            // wdata rd
            begin
                #400;
                repeat(6) begin
                    wdata_rd_out = 0;
                    #10;
                    wdata_rd_out = 1;
                    #10;
                end 
            end
        join
    end

endmodule