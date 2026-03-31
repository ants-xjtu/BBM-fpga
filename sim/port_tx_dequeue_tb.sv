`timescale 1ns / 1ps

module port_tx_dequeue_tb (

);

    parameter PD_WIDTH = 32;
    parameter SRAM_ADDR_WIDTH = 12;
    parameter DRAM_BUCKET_ADDR_WIDTH = 14;
    parameter PREFETCH_ADDR_WIDTH = 9;
    parameter CELL_NUM_WIDTH = 5;
    parameter PORT_WIDTH = 3;
    parameter PD_CELL_NUM = 4;
    parameter WBUFFER_ADDR_WIDTH = 7;
    parameter PACKED_CELL_NUM = 8;
    
    parameter SRAM = 0;
    parameter DRAM = 1;

    // clk and reset
    reg clk;
    reg rst_n;
    // pd in
    reg [PD_WIDTH-1:0] pd_in;
    reg pd_valid_in;
    wire pd_rd; // whether to read next PD
    // pd out
    wire [PD_WIDTH-1:0] pd_out;
    wire pd_valid_out;
    wire [PORT_WIDTH-1:0] pd_port;
    // sram read
    wire sram_read_to_tx;
    wire [PORT_WIDTH-1:0] sram_dequeue_tx_port;
    wire [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer;
    wire [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer;
    wire sram_read_to_tx_first;
    wire sram_dequeue_tx;
    // dram read
    wire dram_read_en;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket;
    wire [PORT_WIDTH-1:0] dram_dequeue_port;
    wire [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer;
    wire [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer;
    // prefetch buffer alloc port
    reg [PREFETCH_ADDR_WIDTH-1:0] next_prefetch_addr; // next cell write addr of prefetch buffer
    wire alloc_prefetch; // whether allocate one cell room
    // start signal
    wire running;

    // make pd
    reg [CELL_NUM_WIDTH-1:0] cell_num_in;
    reg [PORT_WIDTH-1:0] port_in;
    reg location_in = 0;
    reg [SRAM_ADDR_WIDTH-1:0] start_buffer_in;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_in;
    reg [WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr_in;

    // pd out
    wire [CELL_NUM_WIDTH-1:0] cell_num_out;
    wire [PORT_WIDTH-1:0] port_out;
    wire [PREFETCH_ADDR_WIDTH-1:0] prefetch_addr_out;

    assign {prefetch_addr_out, port_out, cell_num_out} = pd_out[CELL_NUM_WIDTH+PORT_WIDTH+PREFETCH_ADDR_WIDTH-1:0];

    always @(*) begin
        if (location_in == 0) begin
            pd_in = {start_buffer_in, location_in, port_in, cell_num_in};
        end
        else begin
            pd_in = {wbuffer_addr_in, dram_bucket_in, location_in, port_in, cell_num_in};
        end
    end

    port_tx_dequeue #(
        .PD_WIDTH(PD_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pd in
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd(pd_rd),
        // pd out
        .pd_out(pd_out),
        .pd_valid_out(pd_valid_out),
        .pd_port(pd_port),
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
        .next_prefetch_addr(next_prefetch_addr),
        .alloc_prefetch(alloc_prefetch),
        // start signal
        .running(running)
    );

    localparam CLOCK_PERIOD = 10;

    always begin
        clk = 1;
        #(CLOCK_PERIOD / 2);
        clk = 0;
        #(CLOCK_PERIOD / 2);
    end

    initial begin
        $dumpfile("port_tx_dequeue_dequeue_tb.vcd");
        $dumpvars(0, port_tx_dequeue_tb);
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            next_prefetch_addr <= 0;
        end
        else begin
            if (alloc_prefetch) begin
                next_prefetch_addr <= next_prefetch_addr + 1;
            end
        end
    end

    initial begin
        rst_n = 0;
        pd_valid_in = 0;
        next_prefetch_addr = 0;

        #11
        rst_n = 1;

        #10
        fork
            // pd in
            begin
                // pd from sram port 0
                pd_valid_in = 1;
                location_in = SRAM;
                cell_num_in = PD_CELL_NUM;
                port_in = 0;
                start_buffer_in = 0;
                #(CLOCK_PERIOD);
                pd_valid_in = 0;

                // pd from dram port 1
                #(CLOCK_PERIOD * 5);
                pd_valid_in = 1;
                location_in = DRAM;
                cell_num_in = PACKED_CELL_NUM;
                port_in = 1;
                dram_bucket_in = 0;
                wbuffer_addr_in = 0;
                #(CLOCK_PERIOD);
                pd_valid_in = 0;
                
                // pd from sram port 2
                #(CLOCK_PERIOD * 14);
                pd_valid_in = 1;
                location_in = SRAM;
                cell_num_in = PD_CELL_NUM;
                port_in = 2;
                start_buffer_in += PD_CELL_NUM;
                // pd from sram port 3
                #(CLOCK_PERIOD);
                pd_valid_in = 1;
                location_in = SRAM;
                cell_num_in = PD_CELL_NUM;
                port_in = 3;
                start_buffer_in += PD_CELL_NUM;
                // pd from dram port 0
                #(PD_CELL_NUM * CLOCK_PERIOD);
                pd_valid_in = 1;
                location_in = DRAM;
                cell_num_in = PACKED_CELL_NUM;
                port_in = 0;
                dram_bucket_in = 1;
                wbuffer_addr_in += PACKED_CELL_NUM;
                // pd from dram port 2
                #(PD_CELL_NUM * CLOCK_PERIOD);
                pd_valid_in = 1;
                location_in = DRAM;
                cell_num_in = PACKED_CELL_NUM;
                port_in = 2;
                dram_bucket_in = 2;
                wbuffer_addr_in += PACKED_CELL_NUM;
                #(PACKED_CELL_NUM * 10);
                // pd from sram port 1
                pd_valid_in = 1;
                location_in = SRAM;
                cell_num_in = PD_CELL_NUM;
                port_in = 1;
                start_buffer_in = 9;
                #(PACKED_CELL_NUM * 10);
                pd_valid_in = 0;
            end
        join
    end

endmodule