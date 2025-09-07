`timescale 1ns / 1ps

module dram_queue_manager_tb (

);
    
    parameter PD_WIDTH = 40;
    parameter PORT_WIDTH = 4;
    parameter PORT_NUM = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter DRAM_BUCKET_ADDR_WIDTH = 16;
    parameter WBUFFER_ADDR_WIDTH = 8;
    parameter DRAM_VOQ_FIFO_DEPTH = 8;
    parameter PD_END = WBUFFER_ADDR_WIDTH + DRAM_BUCKET_ADDR_WIDTH + 1 + PORT_WIDTH + CELL_NUM_WIDTH;

    // clock and reset
    reg clk;
    reg rst_n;
    // dram enqueue
    reg dram_enqueue;
    reg [PORT_WIDTH-1:0] dram_enqueue_port;
    reg [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num = 30;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket;
    reg [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer;
    // dram dequeue
    wire dram_voq_pd_valid_out [0:PORT_NUM-1];
    wire [PD_WIDTH-1:0] dram_voq_pd_out [0:PORT_NUM-1];
    reg dram_voq_pd_rd_out [0:PORT_NUM-1];
    // start signal
    wire running;

    reg [CELL_NUM_WIDTH-1:0] dram_voq_cell_num_out [0:PORT_NUM-1];
    reg [PORT_WIDTH-1:0] dram_voq_port_out [0:PORT_NUM-1];
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_voq_bucket_out [0:PORT_NUM-1];
    reg [WBUFFER_ADDR_WIDTH-1:0] dram_voq_wbuffer_out [0:PORT_NUM-1];
    reg location [0:PORT_NUM-1];

    integer i;
    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            {>>{dram_voq_wbuffer_out[i], dram_voq_bucket_out[i], location[i], dram_voq_port_out[i], dram_voq_cell_num_out[i]}} = dram_voq_pd_out[i][PD_END-1:0];
        end
    end

    dram_queue_manager #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        .dram_enqueue_wbuffer(dram_enqueue_wbuffer),
        // dram dequeue
        .dram_voq_pd_valid_out(dram_voq_pd_valid_out),
        .dram_voq_pd_out(dram_voq_pd_out),
        .dram_voq_pd_rd_out(dram_voq_pd_rd_out),
        // start signal
        .running(running)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("dram_queue_manager_tb.vcd");
        $dumpvars(0, dram_queue_manager_tb);
    end

    initial begin
        rst_n = 0;
        dram_enqueue = 0;
        for (i = 0; i < PORT_NUM; i++) begin
            dram_voq_pd_rd_out[i] = 1;
        end

        #11;
        rst_n = 1;

        #10
        fork
            begin
                dram_enqueue_bucket = 100;
                dram_enqueue_wbuffer = 10;
                dram_enqueue_port = 0;
                dram_enqueue = 1;
                repeat (PORT_NUM - 1) begin
                    #10
                    dram_enqueue_bucket += 100;
                    dram_enqueue_wbuffer += 10;
                    dram_enqueue_port += 1;
                    dram_enqueue = 1;
                end
                #10;
                dram_enqueue = 0;

                #30;
                repeat (4) begin
                    dram_enqueue_bucket += 100;
                    dram_enqueue_wbuffer += 10;
                    dram_enqueue_port = 0;
                    dram_enqueue = 1;
                    #10;
                end
                dram_enqueue = 0;
            end

            begin
                #40
                dram_voq_pd_rd_out[0] = 0;
                #10
                dram_voq_pd_rd_out[1] = 0;
                #10
                dram_voq_pd_rd_out[2] = 0;
                #10
                dram_voq_pd_rd_out[3] = 0;

                #40
                repeat (4) begin
                    dram_voq_pd_rd_out[0] = 1;
                    #10;
                    dram_voq_pd_rd_out[0] = 0;
                    #70;
                end
                dram_voq_pd_rd_out[0] = 1;
            end
        join

        #1000;
        $finish;
    end

endmodule