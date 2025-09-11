`timescale 1ns / 1ps

module prefetch_buffer_manager_tb(

    );

    parameter PD_WIDTH = 40;
    parameter CELL_DATA_WIDTH = 256;
    parameter SRAM_ADDR_WIDTH = 12;
    parameter DRAM_BUCKET_ADDR_WIDTH = 16;
    parameter WBUFFER_ADDR_WIDTH = 4;
    parameter PREFETCH_ADDR_WIDTH = 5;
    parameter CELL_ID_WIDTH = 64;
    parameter PORT_TX_FIFO_DEPTH = 64;
    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter READ_DATA_FIFO_DEPTH = 32;
    parameter PACKED_CELL_NUM = 6;
    parameter PORT_RATE = "400G";

    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;

    // clock and reset
    reg clk;
    reg rst_n;
    // pd in
    reg [PD_WIDTH-1:0] pd_in;
    reg pd_valid_in;
    wire pd_rd;
    // pd out
    wire pd_tx;
    wire [PORT_WIDTH-1:0] port_tx;
    wire cell_tx;
    // cell in
    reg [CELL_DATA_WIDTH-1:0] sram_read_data_in;
    reg [SRAM_READ_META_WIDTH-1:0] sram_read_meta_in;
    reg sram_read_to_tx_in;
    wire sram_read_to_tx_rd_in;
    reg [CELL_DATA_WIDTH-1:0] dram_read_data_in;
    reg [SRAM_READ_META_WIDTH-1:0] dram_read_meta_in;
    reg dram_read_to_tx_in;
    wire dram_read_to_tx_rd_in;
    // sram read
    wire sram_read_to_tx;
    wire [PORT_WIDTH-1:0] sram_dequeue_tx_port;
    wire [CELL_NUM_WIDTH-1:0] sram_dequeue_tx_cell_num;
    wire [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer;
    wire [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer;
    wire [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id;
    wire sram_read_to_tx_first;
    wire sram_dequeue_tx;
    // dram read
    wire dram_read_en;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket;
    wire [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer;
    wire [PORT_WIDTH-1:0] dram_dequeue_port;
    wire [CELL_NUM_WIDTH-1:0] dram_dequeue_cell_num;
    wire [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_addr;
    wire [CELL_ID_WIDTH-1:0] dram_dequeue_cell_id;
    // start signal
    wire running;
    
    reg [CELL_NUM_WIDTH-1:0] cell_num_in;
    reg [PORT_WIDTH-1:0] port_in;
    reg location_in = 0;
    reg [SRAM_ADDR_WIDTH-1:0] start_buffer_in;
    reg [WBUFFER_ADDR_WIDTH-1:0] wbuffer_in;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_in;

    always @(*) begin
        if (location_in == 0) begin
            pd_in = {start_buffer_in, location_in, port_in, cell_num_in};
        end
        else begin
            pd_in = {wbuffer_in, dram_bucket_in, location_in, port_in, cell_num_in};
        end
    end

    reg [CELL_ID_WIDTH-1:0] sram_read_meta_cell_id;
    reg [PREFETCH_ADDR_WIDTH-1:0] sram_read_meta_prefetch_addr;

    assign sram_read_meta_in = {sram_read_meta_prefetch_addr, sram_read_meta_cell_id};

    reg [CELL_ID_WIDTH-1:0] dram_read_meta_cell_id;
    reg [PREFETCH_ADDR_WIDTH-1:0] dram_read_meta_prefetch_addr;

    assign dram_read_meta_in = {dram_read_meta_prefetch_addr, dram_read_meta_cell_id};

    // debug
    wire d_internal_running;
    wire d_port_tx_dequeue_running;
    wire d_prefetch_buffer_enqueue_running;
    wire d_prefetch_buffer_running;
    wire d_port_tx_queue_manager_running;
    wire d_port_tx_scheduler_running;

    prefetch_buffer_manager #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .PORT_TX_FIFO_DEPTH(PORT_TX_FIFO_DEPTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .PORT_RATE(PORT_RATE)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pd in
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd(pd_rd),
        // pd out
        .pd_tx(pd_tx),
        .port_tx(port_tx),
        .cell_tx(cell_tx),
        // cell in
        .sram_read_data_in(sram_read_data_in),
        .sram_read_meta_in(sram_read_meta_in),
        .sram_read_to_tx_in(sram_read_to_tx_in),
        .sram_read_to_tx_rd_in(sram_read_to_tx_rd_in),
        .dram_read_data_in(dram_read_data_in),
        .dram_read_meta_in(dram_read_meta_in),
        .dram_read_to_tx_in(dram_read_to_tx_in),
        .dram_read_to_tx_rd_in(dram_read_to_tx_rd_in),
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
        // start signal
        .running(running),
        // debug
        .d_internal_running(d_internal_running),
        .d_port_tx_dequeue_running(d_port_tx_dequeue_running),
        .d_prefetch_buffer_enqueue_running(d_prefetch_buffer_enqueue_running),
        .d_prefetch_buffer_running(d_prefetch_buffer_running),
        .d_port_tx_scheduler_running(d_port_tx_scheduler_running),
        .d_port_tx_queue_manager_running(d_port_tx_queue_manager_running)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("prefetch_buffer_manager_tb.vcd");
        $dumpvars(0, prefetch_buffer_manager_tb);
    end

    initial begin
        rst_n = 0;
        pd_valid_in = 0;
        sram_read_to_tx_in = 0;
        dram_read_to_tx_in = 0;
        start_buffer_in = 0;
        dram_bucket_in = 0;
        wbuffer_in = 0;
        sram_read_data_in = {CELL_DATA_WIDTH/2{2'b01}};
        dram_read_data_in = {CELL_DATA_WIDTH/2{2'b10}};

        #11;
        rst_n = 1;

        #30;
        fork
            // pd in
            begin
                #320;
                // first pd to sram, port 0
                pd_valid_in = 1;
                location_in = 0; // sram
                cell_num_in = 3;
                port_in = 0;
                start_buffer_in = 0;
                #10
                // second pd to sram, port 2
                pd_valid_in = 1;
                location_in = 0; // sram
                cell_num_in = 3;
                port_in = 2;
                start_buffer_in = 3;
                #30;
                pd_valid_in = 0;
                // fifth pd to dram, port 1
                #20;
                pd_valid_in = 1;
                location_in = 1; // dram
                cell_num_in = PACKED_CELL_NUM;
                port_in = 1;
                wbuffer_in = 0;
                dram_bucket_in = 0;
                #10;
                // sixth pd to sram, port 2
                pd_valid_in = 1;
                location_in = 0; // sram
                cell_num_in = 3;
                port_in = 2;
                start_buffer_in = 12;
                #60;
                // seventh pd to dram, port 3
                pd_valid_in = 1;
                location_in = 1; // dram
                cell_num_in = PACKED_CELL_NUM;
                port_in = 1;
                wbuffer_in = 12;
                dram_bucket_in = 1;
                #30;
                // eighth pd to dram, port 1
                pd_valid_in = 1;
                location_in = 1; // dram
                cell_num_in = PACKED_CELL_NUM;
                port_in = 1;
                dram_bucket_in = 2;
                wbuffer_in = 24;
                #60;
                // ninth pd to sram, port 1
                pd_valid_in = 1;
                location_in = 0; // sram
                cell_num_in = 3;
                port_in = 1;
                start_buffer_in = 27;
                #60;
                pd_valid_in = 0;

            end

            // sram data read in
            begin
                #400;
                sram_read_meta_cell_id = 0;
                sram_read_meta_prefetch_addr = 0;
                sram_read_to_tx_in = 1;
                #10;
                repeat (5) begin
                    sram_read_meta_cell_id += 1;
                    sram_read_meta_prefetch_addr += 1;
                    sram_read_to_tx_in = 1;
                    sram_read_data_in += 1;
                    #10;
                end
                sram_read_to_tx_in = 0;

                #180;
                sram_read_meta_cell_id = 11;
                sram_read_meta_prefetch_addr = 11;
                repeat (3) begin
                    sram_read_meta_cell_id += 1;
                    sram_read_meta_prefetch_addr += 1;
                    sram_read_to_tx_in = 1;
                    sram_read_data_in += 1;
                    #10;
                end
                sram_read_to_tx_in = 0;

                #360;
                sram_read_meta_cell_id = 26;
                sram_read_meta_prefetch_addr = 26;
                repeat (3) begin
                    sram_read_meta_cell_id += 1;
                    sram_read_meta_prefetch_addr += 1;
                    sram_read_to_tx_in = 1;
                    sram_read_data_in += 1;
                    #10;
                end
                sram_read_to_tx_in = 0;
            end

            // dram data read in
            begin
                #600;
                dram_read_meta_cell_id = 5;
                dram_read_meta_prefetch_addr = 5;
                repeat (6) begin
                    dram_read_meta_cell_id += 1;
                    dram_read_meta_prefetch_addr += 1;
                    dram_read_to_tx_in = 1;
                    dram_read_data_in += 1;
                    #10;
                end
                dram_read_to_tx_in = 0;

                #120;
                dram_read_meta_cell_id = 14;
                dram_read_meta_prefetch_addr = 14;
                repeat (12) begin
                    dram_read_meta_cell_id += 1;
                    dram_read_meta_prefetch_addr += 1;
                    dram_read_to_tx_in = 1;
                    dram_read_data_in += 1;
                    #10;
                end
                dram_read_to_tx_in = 0;
            end
        join

        #1000
        $finish;
    end

endmodule
