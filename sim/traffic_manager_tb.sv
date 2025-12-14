`timescale 1ns / 1ps

module traffic_manager_tb (

);

    parameter PD_WIDTH = 40;
    parameter CELL_DATA_WIDTH = 8;
    parameter SRAM_ADDR_WIDTH = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter PD_NUM_WIDTH = 64;
    parameter DRAM_BUCKET_ADDR_WIDTH = 4;
    parameter WBUFFER_ADDR_WIDTH = 3;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter REQ_TYPE_WIDTH = 1;
    parameter PREFETCH_ADDR_WIDTH = 4;
    parameter CELL_ID_WIDTH = 8;
    parameter SRAM_READ_REQ_FIFO_DEPTH = 32;
    parameter RBUFFER_FIFO_DEPTH = 32;
    parameter DRAM_READ_REQ_FIFO_DEPTH = 32;
    parameter DRAM_VOQ_FIFO_DEPTH = 64;
    parameter SRAM_VOQ_FIFO_DEPTH = 32;
    parameter PORT_TX_FIFO_DEPTH = 64;
    parameter READ_DATA_FIFO_DEPTH = 32;
    parameter PACKED_PD_NUM = 2;
    parameter PD_CELL_NUM = 3;
    parameter PACKED_CELL_NUM = 6;
    parameter VOQ_DEPTH_WIDTH = 20;
    parameter MAX_DRAM_VOQ_DEPTH = 3;
    parameter STOP_EVICT_TH = 2;
    parameter string PORT_RATE = "400G";
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH;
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
    wire [CELL_DATA_WIDTH-1:0] wdata_out;
    wire wdata_valid_out;
    reg wdata_rd_out;
    wire [REQ_WIDTH-1:0] req_out;
    wire req_valid_out;
    reg req_rd_out;
    reg [CELL_DATA_WIDTH-1:0] rdata_in;
    reg rdata_valid_in;
    wire rdata_rd_in;
    // sram write req
    wire sram_write_en;
    wire [SRAM_ADDR_WIDTH-1:0] sram_write_addr;
    wire [CELL_DATA_WIDTH-1:0] sram_write_data;
    // sram read req
    wire sram_read_en;
    wire [SRAM_ADDR_WIDTH-1:0] sram_read_addr;
    // sram read data
    reg sram_read_data_valid_in;
    reg [CELL_DATA_WIDTH-1:0] sram_read_data_in;
    // congestion manager
    wire [PD_NUM_WIDTH-1:0] total_pkt;
    wire [PD_NUM_WIDTH-1:0] accepted_pkt;
    wire [PD_NUM_WIDTH-1:0] dropped_pkt [0:PORT_NUM-1];
    wire [PD_NUM_WIDTH-1:0] total_dropped_pkt;
    // wire [PD_NUM_WIDTH-1:0] sram_buffered_pd;
    // wire [PD_NUM_WIDTH-1:0] dram_buffered_pd;
    wire [SRAM_ADDR_WIDTH:0] free_sram_cells;
    wire [SRAM_ADDR_WIDTH-1:0] sram_voq_len [0:PORT_NUM-1];
    wire [VOQ_DEPTH_WIDTH-1:0] voq_len [0:PORT_NUM-1];
    wire [VOQ_DEPTH_WIDTH-1:0] dram_voq_len [0:PORT_NUM-1];
    wire voq_state [0:PORT_NUM-1];
    // start signal
    wire running;
    // debug
    wire d_decrease_dram_voq_credit [0:PORT_NUM-1];
    wire d_decrease_egress_queue_credit [0:PORT_NUM-1];
    wire [SRAM_ADDR_WIDTH:0] d_drop_th;
    wire [SRAM_ADDR_WIDTH:0] d_evict_th;
    wire d_dram_enqueue;
    wire [PREFETCH_ADDR_WIDTH:0] d_egress_queue_balance [0:PORT_NUM-1];
 
    wire req_type;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_addr;

    assign {req_addr, req_type} = req_out;

    traffic_manager #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .RBUFFER_FIFO_DEPTH(RBUFFER_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH),
        .PORT_TX_FIFO_DEPTH(PORT_TX_FIFO_DEPTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .PACKED_PD_NUM(PACKED_PD_NUM),
        .PD_CELL_NUM(PD_CELL_NUM),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH),
        .STOP_EVICT_TH(STOP_EVICT_TH),
        .PORT_RATE(PORT_RATE)
    ) UUT (
        // debug
        .d_decrease_dram_voq_credit(d_decrease_dram_voq_credit),
        .d_decrease_egress_queue_credit(d_decrease_egress_queue_credit),
        .d_drop_th(d_drop_th),
        .d_evict_th(d_evict_th),
        .d_dram_enqueue(d_dram_enqueue),
        .d_egress_queue_balance(d_egress_queue_balance),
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
        // sram write req
        .sram_write_en(sram_write_en),
        .sram_write_addr(sram_write_addr),
        .sram_write_data(sram_write_data),
        // sram read req
        .sram_read_en(sram_read_en),
        .sram_read_addr(sram_read_addr),
        // sram read data
        .sram_read_data_valid_in(sram_read_data_valid_in),
        .sram_read_data_in(sram_read_data_in),
        // congestion manager
        .total_pkt(total_pkt),
        .accepted_pkt(accepted_pkt),
        .dropped_pkt(dropped_pkt),
        .total_dropped_pkt(total_dropped_pkt),
        // .sram_buffered_pd(sram_buffered_pd),
        // .dram_buffered_pd(dram_buffered_pd),
        .free_sram_cells(free_sram_cells),
        .sram_voq_len(sram_voq_len),
        .voq_len(voq_len),
        .dram_voq_len(dram_voq_len),
        .voq_state(voq_state),
        // start signal
        .running(running)
    );

    always @(posedge clk) begin
        if (~rst_n) begin
            cell_in <= 100;
        end
        else begin
            cell_in <= cell_in + 1;
        end
    end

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
        cell_num_in = 3;
        pkt_valid = 0;
        req_rd_out = 0;
        wdata_rd_out = 0;
        rdata_valid_in = 0;
        rdata_in = 100;

        sram_read_data_in = 100;
        sram_read_data_valid_in = 0;

        #11;
        rst_n = 1;
        req_rd_out = 1;
        wdata_rd_out = 1;

        #210;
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
                    port_in = 3;
                    #30;
                    port_in = 1;
                    #30;
                    port_in = 3;
                    #30;
                end
                pkt_valid = 0;
                #30;
                cell_valid_in = 0;
            end

            // sram read data
            begin
                #200;
                repeat (12) begin
                    sram_read_data_valid_in = 1;
                    sram_read_data_in += 1;
                    #10;
                end
                sram_read_data_valid_in = 0;
                #100;
                repeat (6) begin
                    sram_read_data_valid_in = 1;
                    sram_read_data_in += 1;
                    #10;
                end
                sram_read_data_valid_in = 0;
                #150;
                repeat (6) begin
                    sram_read_data_valid_in = 1;
                    sram_read_data_in += 1;
                    #10;
                end
                sram_read_data_valid_in = 0;
            end

            begin
                #680;
                
                // repeat (PACKED_CELL_NUM) begin
                //     rdata_in += 1;
                //     rdata_valid_in = 1;
                //     #10;
                //     rdata_valid_in = 0;
                //     #10;
                // end
                // #70;
                // repeat (6) begin
                //     rdata_valid_in = 1;
                //     rdata_in += 1;
                //     #10;
                //     rdata_valid_in = 0;
                //     #10;
                // end
            end
        join
    end

endmodule