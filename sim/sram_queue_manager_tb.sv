`timescale 1ns / 1ps

module sram_queue_manager_tb (

);
    
    parameter PD_WIDTH = 40;
    parameter PORT_WIDTH = 4;
    parameter PORT_NUM = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter SRAM_ADDR_WIDTH = 12;
    parameter SRAM_VOQ_FIFO_DEPTH = 8;
    parameter PD_END = SRAM_ADDR_WIDTH + 1 + PORT_WIDTH + CELL_NUM_WIDTH;

    // clock and reset
    reg clk;
    reg rst_n;
    // sram enqueue
    reg sram_enqueue;
    reg [PORT_WIDTH-1:0] sram_enqueue_port;
    reg [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num = 3;
    reg [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer;
    // sram dequeue
    wire sram_voq_pd_valid_out [0:PORT_NUM-1];
    wire [PD_WIDTH-1:0] sram_voq_pd_out [0:PORT_NUM-1];
    reg sram_voq_pd_rd_out [0:PORT_NUM-1];
    // voq len
    wire [$clog2(SRAM_VOQ_FIFO_DEPTH)-1:0] sram_voq_depth [0:PORT_NUM-1];
    // start signal
    wire running;

    reg [CELL_NUM_WIDTH-1:0] sram_voq_cell_num_out [0:PORT_NUM-1];
    reg [PORT_WIDTH-1:0] sram_voq_port_out [0:PORT_NUM-1];
    reg [SRAM_ADDR_WIDTH-1:0] sram_voq_start_buffer_out [0:PORT_NUM-1];
    reg location [0:PORT_NUM-1];

    integer i;
    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            {>>{sram_voq_start_buffer_out[i], location[i], sram_voq_port_out[i], sram_voq_cell_num_out[i]}} = sram_voq_pd_out[i][PD_END-1:0];
        end
    end

    sram_queue_manager #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram enqueue
        .sram_enqueue(sram_enqueue),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_enqueue_start_buffer(sram_enqueue_start_buffer),
        // sram dequeue
        .sram_voq_pd_valid_out(sram_voq_pd_valid_out),
        .sram_voq_pd_out(sram_voq_pd_out),
        .sram_voq_pd_rd_out(sram_voq_pd_rd_out),
        // voq len
        .sram_voq_depth(sram_voq_depth),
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
        $dumpfile("sram_queue_manager_tb.vcd");
        $dumpvars(0, sram_queue_manager_tb);
    end

    initial begin
        rst_n = 0;
        sram_enqueue = 0;
        for (i = 0; i < PORT_NUM; i++) begin
            sram_voq_pd_rd_out[i] = 1;
        end

        #11;
        rst_n = 1;

        #10
        fork
            begin
                sram_enqueue_start_buffer = 100;
                sram_enqueue_port = 0;
                sram_enqueue = 1;
                repeat (PORT_NUM - 1) begin
                    #10
                    sram_enqueue_start_buffer += 100;
                    sram_enqueue_port += 1;
                    sram_enqueue = 1;
                end
                #10;
                sram_enqueue = 0;

                #30;
                repeat (4) begin
                    sram_enqueue_start_buffer += 100;
                    sram_enqueue_port = 0;
                    sram_enqueue = 1;
                    #10;
                end
                sram_enqueue = 0;
            end

            begin
                #50
                sram_voq_pd_rd_out[0] = 0;
                #10
                sram_voq_pd_rd_out[1] = 0;
                #10
                sram_voq_pd_rd_out[2] = 0;
                #10
                sram_voq_pd_rd_out[3] = 0;

                #40
                repeat (4) begin
                    sram_voq_pd_rd_out[0] = 1;
                    #10;
                    sram_voq_pd_rd_out[0] = 0;
                    #70;
                end
                sram_voq_pd_rd_out[0] = 1;
            end
        join

        #1000;
        $finish;
    end

endmodule