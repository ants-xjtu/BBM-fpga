`timescale 1ns / 1ps

module dram_packet_buffer_tb (

);

    parameter CELL_DATA_WIDTH = 4096;
    parameter CELL_NUM_WIDTH = 5;
    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter AXI_PORT_NUM = 8;
    parameter AXI_PORT_WIDTH = 4;
    parameter DRAM_BUCKET_ADDR_WIDTH = 4;
    parameter TXN_DATA_WIDTH = 512;
    parameter WBUFFER_ADDR_WIDTH = 4;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter REQ_TYPE_WIDTH = 1;
    parameter BURST_LENGTH = 4;
    parameter PREFETCH_ADDR_WIDTH = 10;
    parameter CELL_ID_WIDTH = 64;
    parameter HBM_DATA_WIDTH = 256;
    parameter RBUFFER_FIFO_DEPTH = 32;
    parameter DRAM_READ_REQ_FIFO_DEPTH = 256;
    parameter DRAM_WRITE_REQ_FIFO_DEPTH = 256;
    parameter WBUFFER_READ_REQ_FIFO_DEPTH = 256;
    parameter PACKED_CELL_NUM = 6;
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH;
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;
    localparam DRAM_READ_META_WIDTH = SRAM_READ_META_WIDTH + DRAM_BUCKET_ADDR_WIDTH;
    
    // clock and reset
    reg clk;
    reg rst_n;
    // dram write
    reg dram_write_en;
    wire dram_write_rd;
    reg [CELL_DATA_WIDTH-1:0] cell_sram_to_dram;
    reg [PORT_WIDTH-1:0] cell_sram_to_dram_port;
    // dram enqueue
    wire dram_enqueue;
    wire [PORT_WIDTH-1:0] dram_enqueue_port;
    wire [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket;
    wire [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer;
    // dram dequeue
    reg dram_read_en;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket;
    reg [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer;
    reg [PORT_WIDTH-1:0] dram_dequeue_port;
    reg [CELL_NUM_WIDTH-1:0] dram_dequeue_cell_num;
    reg [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer;
    reg [CELL_ID_WIDTH-1:0] dram_dequeue_cell_id;
    wire dram_dequeue;
    // dram read data out
    wire [CELL_DATA_WIDTH-1:0] dram_read_data_out;
    wire [SRAM_READ_META_WIDTH-1:0] read_meta_out;
    wire dram_read_to_tx;
    reg dram_read_to_tx_rd;
    // interface of dram
    wire [TXN_DATA_WIDTH-1:0] wdata_out [0:AXI_PORT_NUM-1];
    wire wdata_valid_out [0:AXI_PORT_NUM-1];
    reg wdata_rd_out [0:AXI_PORT_NUM-1];
    wire [REQ_WIDTH-1:0] req_out [0:AXI_PORT_NUM-1];
    wire req_valid_out [0:AXI_PORT_NUM-1];
    reg req_rd_out [0:AXI_PORT_NUM-1];
    reg [TXN_DATA_WIDTH-1:0] rdata_in [0:AXI_PORT_NUM-1];
    reg rdata_valid_in [0:AXI_PORT_NUM-1];
    wire rdata_rd_in [0:AXI_PORT_NUM-1];
    // congestion manager
    wire free_dram_bucket;
    // credits
    wire increase_sram_to_dram_credit;
    wire increase_dram_read_to_tx_credit;
    // start signal
    wire running;

    // debug
    wire d_dram_enqueue_running;
    wire d_dram_dequeue_running;
    wire d_dram_control_running;
    wire d_dram_bucket_list_running;
    wire d_dram_bucket_ref_cnt_running;
    wire d_dram_load_balance_running;

    reg req_type [0:AXI_PORT_NUM-1];
    reg [BURST_LENGTH-1:0] burst_length [0:AXI_PORT_NUM-1];
    reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_addr [0:AXI_PORT_NUM-1];

    integer i;
    always @(*) begin
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            {>>{req_addr[i], req_type[i], burst_length[i]}} = req_out[i];
        end
    end

    dram_packet_buffer #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .RBUFFER_FIFO_DEPTH(RBUFFER_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_WRITE_REQ_FIFO_DEPTH(DRAM_WRITE_REQ_FIFO_DEPTH),
        .WBUFFER_READ_REQ_FIFO_DEPTH(WBUFFER_READ_REQ_FIFO_DEPTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // dram write
        .dram_write_en(dram_write_en),
        .dram_write_rd(dram_write_rd),
        .cell_sram_to_dram(cell_sram_to_dram),
        .cell_sram_to_dram_port(cell_sram_to_dram_port),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        .dram_enqueue_wbuffer(dram_enqueue_wbuffer),
        // dram dequeue
        .dram_read_en(dram_read_en),
        .dram_dequeue_bucket(dram_dequeue_bucket),
        .dram_dequeue_wbuffer(dram_dequeue_wbuffer),
        .dram_dequeue_port(dram_dequeue_port),
        .dram_dequeue_cell_num(dram_dequeue_cell_num),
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
        // congestion manager
        .free_dram_bucket(free_dram_bucket),
        // credits
        .increase_sram_to_dram_credit(increase_sram_to_dram_credit),
        .increase_dram_read_to_tx_credit(increase_dram_read_to_tx_credit),
        // start signal
        .running(running),
        // debug
        .d_dram_enqueue_running(d_dram_enqueue_running),
        .d_dram_dequeue_running(d_dram_dequeue_running),
        .d_dram_control_running(d_dram_control_running),
        .d_dram_bucket_list_running(d_dram_bucket_list_running),
        .d_dram_bucket_ref_cnt_running(d_dram_bucket_ref_cnt_running),
        .d_dram_load_balance_running(d_dram_load_balance_running)
    );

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
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            wdata_rd_out[i] = 1;
            req_rd_out[i] = 1;
            rdata_valid_in[i] = 0;
        end
        cell_sram_to_dram = {{TXN_DATA_WIDTH/4{4'h1}}, 
            {TXN_DATA_WIDTH/4{4'h2}},
            {TXN_DATA_WIDTH/4{4'h3}},
            {TXN_DATA_WIDTH/4{4'h4}},
            {TXN_DATA_WIDTH/4{4'h5}},
            {TXN_DATA_WIDTH/4{4'h6}},
            {TXN_DATA_WIDTH/4{4'h7}},
            {TXN_DATA_WIDTH/4{4'h8}}};

        #11;
        rst_n = 1;

        #200;
        fork
            // dram enqueue
            begin
                repeat (6) begin
                    dram_write_en = 1;
                    cell_sram_to_dram_port = 1;
                    #10;
                end
                dram_write_en = 0;
                #30;
                repeat (12) begin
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
                dram_dequeue_wbuffer = 0;
                dram_dequeue_port = 1;
                dram_dequeue_cell_num = 3;
                dram_dequeue_prefetch_buffer = 0;
                dram_dequeue_cell_id = 0;
                #10;
                repeat (5) begin
                    dram_read_en = 1;
                    dram_dequeue_bucket = 0;
                    dram_dequeue_wbuffer = 0;
                    dram_dequeue_port = 1;
                    dram_dequeue_cell_num = 3;
                    dram_dequeue_prefetch_buffer += 1;
                    dram_dequeue_cell_id += 1;
                    #10;
                end
                dram_read_en = 0;
                #30;
                repeat (6) begin
                    dram_read_en = 1;
                    dram_dequeue_bucket = 1;
                    dram_dequeue_wbuffer = 6;
                    dram_dequeue_port = 2;
                    dram_dequeue_cell_num = 3;
                    dram_dequeue_prefetch_buffer += 1;
                    dram_dequeue_cell_id += 1;
                    #10;
                end
                repeat (6) begin
                    dram_read_en = 1;
                    dram_dequeue_bucket = 2;
                    dram_dequeue_wbuffer = 12;
                    dram_dequeue_port = 2;
                    dram_dequeue_cell_num = 3;
                    dram_dequeue_prefetch_buffer += 1;
                    dram_dequeue_cell_id += 1;
                    #10;
                end
                dram_read_en = 0;
            end

            // rdata
            begin
                #200;
                repeat (6) begin
                    for (i = 0; i < AXI_PORT_NUM; i++) begin
                        rdata_in[i] = {TXN_DATA_WIDTH/2{2'b01}};
                        rdata_valid_in[i] = 1;
                    end
                    #10;
                    for (i = 0; i < AXI_PORT_NUM; i++) begin
                        rdata_valid_in[i] = 0;
                    end
                    #10;
                end
                #70;
                repeat (6) begin
                    rdata_in[0] = {TXN_DATA_WIDTH/4{4'h1}};
                    rdata_in[1] = {TXN_DATA_WIDTH/4{4'h2}};
                    rdata_in[2] = {TXN_DATA_WIDTH/4{4'h3}};
                    rdata_in[3] = {TXN_DATA_WIDTH/4{4'h4}};
                    rdata_in[4] = {TXN_DATA_WIDTH/4{4'h5}};
                    rdata_in[5] = {TXN_DATA_WIDTH/4{4'h6}};
                    rdata_in[6] = {TXN_DATA_WIDTH/4{4'h7}};
                    rdata_in[7] = {TXN_DATA_WIDTH/4{4'h8}};
                    for (i = 0; i < AXI_PORT_NUM; i++) begin
                        rdata_valid_in[i] = 1;
                    end
                    #10;
                    for (i = 0; i < AXI_PORT_NUM; i++) begin
                        rdata_valid_in[i] = 0;
                    end
                    #10;
                end
            end

            begin
                #370
                repeat (12) begin
                    dram_read_to_tx_rd = 0;
                    #10;
                    dram_read_to_tx_rd = 1;
                    #10;
                end
            end

            // wdata rd
            begin
                #220;
                wdata_rd_out[0] = 0;
                wdata_rd_out[2] = 0;
                #10;
                wdata_rd_out[2] = 1;
                #10;
                wdata_rd_out[0] = 1;
            end
        join
    end

endmodule