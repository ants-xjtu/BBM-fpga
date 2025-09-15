`timescale 1ns / 1ps

module traffic_manager_tb (

);

    parameter PD_WIDTH = 40;
    parameter CELL_DATA_WIDTH = 4096;
    parameter SRAM_ADDR_WIDTH = 5;
    parameter CELL_NUM_WIDTH = 5;
    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter PD_NUM_WIDTH = 64;
    parameter AXI_PORT_NUM = 8;
    parameter AXI_PORT_WIDTH = 4;
    parameter DRAM_BUCKET_ADDR_WIDTH = 5;
    parameter TXN_DATA_WIDTH = 512;
    parameter WBUFFER_ADDR_WIDTH = 5;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter REQ_TYPE_WIDTH = 1;
    parameter BURST_LENGTH = 4;
    parameter PREFETCH_ADDR_WIDTH = 5;
    parameter CELL_ID_WIDTH = 64;
    parameter HBM_DATA_WIDTH = 256;
    parameter SRAM_READ_REQ_FIFO_DEPTH = 32;
    parameter RBUFFER_FIFO_DEPTH = 32;
    parameter DRAM_READ_REQ_FIFO_DEPTH = 256;
    parameter DRAM_WRITE_REQ_FIFO_DEPTH = 256;
    parameter WBUFFER_READ_REQ_FIFO_DEPTH = 256;
    parameter DRAM_VOQ_FIFO_DEPTH = 65536;
    parameter SRAM_VOQ_FIFO_DEPTH = 2048;
    parameter PORT_TX_FIFO_DEPTH = 64;
    parameter READ_DATA_FIFO_DEPTH = 32;
    parameter PACKED_CELL_NUM = 6;
    parameter CONGEST_HIGH_TH = 12;
    parameter CONGEST_LOW_TH = 6;
    parameter string PORT_RATE = "400G";
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH;
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;
    
    // clock and reset
    reg clk;
    reg rst_n;
    // pkt in
    reg [CELL_DATA_WIDTH-1:0] cell_in;
    reg cell_valid_in;
    wire cell_rd;
    reg [PORT_WIDTH-1:0] port_in;
    reg [CELL_NUM_WIDTH-1:0] cell_num_in;
    reg pkt_valid;
    wire next_pkt;
    // pkt out
    wire pd_tx;
    wire [PORT_WIDTH-1:0] port_tx;
    wire cell_tx;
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
    wire [PD_NUM_WIDTH-1:0] total_pd;
    wire [PD_NUM_WIDTH-1:0] accepted_pd;
    wire [PD_NUM_WIDTH-1:0] dropped_pd;
    wire [PD_NUM_WIDTH-1:0] sram_buffered_pd;
    wire [PD_NUM_WIDTH-1:0] dram_buffered_pd;
    wire [SRAM_ADDR_WIDTH:0] free_sram_cells;
    wire [DRAM_BUCKET_ADDR_WIDTH:0] free_dram_buckets;
    wire [SRAM_ADDR_WIDTH:0] sram_voq_len [0:PORT_NUM-1];
    wire sram_voq_enter_congest_state [0:PORT_NUM-1];
    wire sram_voq_remove_congest_state [0:PORT_NUM-1];
    wire [1:0] sram_voq_state [0:PORT_NUM-1];
    // credit reg
    wire [PREFETCH_ADDR_WIDTH:0] port_tx_credit [0:PORT_NUM-1];
    wire [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit;
    wire [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit;
    wire [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance [0:PORT_NUM-1];
    wire [$clog2(SRAM_VOQ_FIFO_DEPTH):0] sram_voq_balance [0:PORT_NUM-1];
    // start signal
    wire running;
    // debug
    wire d_buffer_manager_running;
    wire d_queue_manager_running;
    wire d_sram_to_dram_dequeue_running;
    wire d_prefetch_buffer_manager_running;
    wire d_sram_read_to_dram;
    wire d_sram_to_dram_dequeue;
    wire d_dram_enqeueue;
    wire d_dram_read_en;
    wire d_sram_voq_pd_valid [0:PORT_NUM-1];
    wire d_sram_voq_pd_rd [0:PORT_NUM-1];

    reg req_type [0:AXI_PORT_NUM-1];
    reg [BURST_LENGTH-1:0] burst_length [0:AXI_PORT_NUM-1];
    reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_addr [0:AXI_PORT_NUM-1];

    integer i;
    always @(*) begin
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            {>>{req_addr[i], req_type[i], burst_length[i]}} = req_out[i];
        end
    end

    traffic_manager #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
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
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .RBUFFER_FIFO_DEPTH(RBUFFER_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_WRITE_REQ_FIFO_DEPTH(DRAM_WRITE_REQ_FIFO_DEPTH),
        .WBUFFER_READ_REQ_FIFO_DEPTH(WBUFFER_READ_REQ_FIFO_DEPTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH),
        .PORT_TX_FIFO_DEPTH(PORT_TX_FIFO_DEPTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .CONGEST_HIGH_TH(CONGEST_HIGH_TH),
        .CONGEST_LOW_TH(CONGEST_LOW_TH),
        .PORT_RATE(PORT_RATE)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pkt in
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        .port_in(port_in),
        .cell_num_in(cell_num_in),
        .pkt_valid(pkt_valid),
        .next_pkt(next_pkt),
        // pkt out
        .pd_tx(pd_tx),
        .port_tx(port_tx),
        .cell_tx(cell_tx),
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
        .total_pd(total_pd),
        .accepted_pd(accepted_pd),
        .dropped_pd(dropped_pd),
        .sram_buffered_pd(sram_buffered_pd),
        .dram_buffered_pd(dram_buffered_pd),
        .free_sram_cells(free_sram_cells),
        .free_dram_buckets(free_dram_buckets),
        .sram_voq_len(sram_voq_len),
        .sram_voq_enter_congest_state(sram_voq_enter_congest_state),
        .sram_voq_remove_congest_state(sram_voq_remove_congest_state),
        .sram_voq_state(sram_voq_state),
        // credit reg
        .port_tx_credit(port_tx_credit),
        .sram_to_dram_credit(sram_to_dram_credit),
        .sram_read_to_tx_credit(sram_read_to_tx_credit),
        .sram_read_to_dram_credit(sram_read_to_dram_credit),
        .dram_read_to_tx_credit(dram_read_to_tx_credit),
        .dram_voq_balance(dram_voq_balance),
        .sram_voq_balance(sram_voq_balance),
        // start signal
        .running(running),
        // debug
        .d_buffer_manager_running(d_buffer_manager_running),
        .d_queue_manager_running(d_queue_manager_running),
        .d_sram_to_dram_dequeue_running(d_sram_to_dram_dequeue_running),
        .d_prefetch_buffer_manager_running(d_prefetch_buffer_manager_running),
        .d_sram_to_dram_dequeue(d_sram_to_dram_dequeue),
        .d_sram_read_to_dram(d_sram_read_to_dram),
        .d_dram_enqueue(d_dram_enqeueue),
        .d_dram_read_en(d_dram_read_en),
        .d_sram_voq_pd_valid(d_sram_voq_pd_valid),
        .d_sram_voq_pd_rd(d_sram_voq_pd_rd)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("traffic_manager_tb.vcd");
        $dumpvars(0, traffic_manager_tb);
    end

    initial begin
        rst_n = 0;
        cell_valid_in = 0;
        cell_in = {{TXN_DATA_WIDTH/4{4'h1}}, 
            {TXN_DATA_WIDTH/4{4'h2}},
            {TXN_DATA_WIDTH/4{4'h3}},
            {TXN_DATA_WIDTH/4{4'h4}},
            {TXN_DATA_WIDTH/4{4'h5}},
            {TXN_DATA_WIDTH/4{4'h6}},
            {TXN_DATA_WIDTH/4{4'h7}},
            {TXN_DATA_WIDTH/4{4'h8}}};
        cell_num_in = 3;
        pkt_valid = 0;
        rdata_in[0] = {TXN_DATA_WIDTH/4{4'h1}};
        rdata_in[1] = {TXN_DATA_WIDTH/4{4'h2}};
        rdata_in[2] = {TXN_DATA_WIDTH/4{4'h3}};
        rdata_in[3] = {TXN_DATA_WIDTH/4{4'h4}};
        rdata_in[4] = {TXN_DATA_WIDTH/4{4'h5}};
        rdata_in[5] = {TXN_DATA_WIDTH/4{4'h6}};
        rdata_in[6] = {TXN_DATA_WIDTH/4{4'h7}};
        rdata_in[7] = {TXN_DATA_WIDTH/4{4'h8}};
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            wdata_rd_out[i] = 1;
            req_rd_out[i] = 1;
            rdata_valid_in[i] = 0;
        end

        #11;
        rst_n = 1;

        #360;
        fork
            // sram enqueue
            begin
                pkt_valid = 1;
                cell_valid_in = 1;
                cell_num_in = 3;
                port_in = 0;
                #10;
                port_in = 1;
                #30;
                port_in = 2;
                #30;
                port_in = 3;
                #30;
                repeat (10) begin
                    port_in = 1;
                    #30;
                    port_in = 1;
                    #30;
                    port_in = 1;
                    #30;
                    port_in = 0;
                    #30;
                end
                pkt_valid = 0;
                #30;
                cell_valid_in = 0;
            end

            begin
                #680;
                repeat (6) begin
                    for (i = 0; i < AXI_PORT_NUM; i++) begin
                        rdata_valid_in[i] = 1;
                    end
                    #10;
                end
                for (i = 0; i < AXI_PORT_NUM; i++) begin
                    rdata_valid_in[i] = 0;
                end
            end
        join
    end

endmodule