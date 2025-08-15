`timescale 1ns / 1ps

module queuing_system_tb(

    );

    parameter PD_WIDTH = 128;
    parameter GLOBAL_PD_FIFO_DEPTH = 1 << 10;
    parameter PREFETCH_PD_FIFO_DEPTH = 1 << 2;
    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;

    reg clk;
    reg rst_n;

    reg [PD_WIDTH-1:0] pd_in;
    reg pd_valid_in;
    reg [PORT_WIDTH-1:0] pd_port;
    wire pd_global_queue_rd [0:PORT_NUM-1];

    wire [PD_WIDTH-1:0] pd_out;
    wire pd_valid_out;
    reg pd_rd_out;
    reg [$clog2(PREFETCH_PD_FIFO_DEPTH):0] pd_prefetch_queue_free_slots [0:PORT_NUM-1];

    wire [PD_WIDTH-1:0] d_pd_l1_0;
    wire [PD_WIDTH-1:0] d_pd_l1_1;
    wire d_pd_l1_valid_0;
    wire d_pd_l1_valid_1;
    wire d_port_l1_0;
    wire d_port_l1_1;

    queuing_system #(
        .PD_WIDTH(PD_WIDTH),
        .GLOBAL_PD_FIFO_DEPTH(GLOBAL_PD_FIFO_DEPTH),
        .PREFETCH_PD_FIFO_DEPTH(PREFETCH_PD_FIFO_DEPTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_port(pd_port),
        .pd_global_queue_rd(pd_global_queue_rd),
        .pd_out(pd_out),
        .pd_valid_out(pd_valid_out),
        .pd_rd_out(pd_rd_out),
        .pd_prefetch_queue_free_slots(pd_prefetch_queue_free_slots),
        .d_pd_l1_0(d_pd_l1_0),
        .d_pd_l1_1(d_pd_l1_1),
        .d_pd_l1_valid_0(d_pd_l1_valid_0),
        .d_pd_l1_valid_1(d_pd_l1_valid_1),
        .d_port_l1_0(d_port_l1_0),
        .d_port_l1_1(d_port_l1_1)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5; 
    end

    initial begin
        $dumpfile("queuing_system_tb.vcd");
        $dumpvars(0, queuing_system_tb);
    end

    integer i;
    initial begin
        rst_n = 0;
        pd_valid_in = 0;
        pd_rd_out = 1;
        pd_in = 0;
        pd_port = 0;
        for (i = 0; i < PORT_NUM; i++) begin
            pd_prefetch_queue_free_slots[i] = 4;
        end
        
        #11
        rst_n = 1;

        // test single pd
        // first pd
        #10
        pd_valid_in = 1;
        pd_in = 1024;
        pd_port = 0;

        #10
        pd_valid_in = 0;

        #40
        pd_rd_out = 0;

        #30
        pd_rd_out = 1;

        // second pd
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 2;
        #10
        pd_valid_in = 0;

        #40
        pd_rd_out = 0;

        #30
        pd_rd_out = 1;

        // test consecutive pds
        // pd port 0
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 0;

        #10
        pd_valid_in = 0;

        #30
        // pd port 1
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 1;

        #10
        pd_rd_out = 0;
        pd_valid_in = 0;

        #30
        pd_rd_out = 1;

        // pd port 2
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 2;

        #10
        pd_rd_out = 0;
        pd_valid_in = 0;

        #30
        pd_rd_out = 1;

        // pd port 3
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 3;

        #10
        pd_rd_out = 0;
        pd_valid_in = 0;

        #30
        pd_rd_out = 1;

        // test burst for port 1
        // first pd
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 1;

        #10
        pd_rd_out = 0;
        pd_valid_in = 0;

        #30
        pd_rd_out = 1;
        // second pd
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 1;

        #10
        pd_rd_out = 0;
        pd_valid_in = 0;        
        
        #30
        pd_rd_out = 1;
        // third pd
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 1;

        #10
        pd_rd_out = 0;
        pd_valid_in = 0;
        
        #30
        pd_rd_out = 1;
        // fourth pd
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 1;

        #10
        pd_rd_out = 0;
        
        pd_valid_in = 0;
        
        #20
        pd_prefetch_queue_free_slots[1] -= 1; // 3

        #10
        pd_rd_out = 1;
        // test two flow
        // flow for port 1
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 1;

        #10
        pd_rd_out = 0;
        
        pd_valid_in = 0;

        #20
        pd_prefetch_queue_free_slots[1] -= 1; // 2

        #10
        pd_rd_out = 1;
        // flow for port 0
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 0;

        #10
        pd_rd_out = 1;
        pd_valid_in = 0;

        #20
        pd_prefetch_queue_free_slots[1] -= 1; // 1

        #10
        pd_rd_out = 1;
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 1;

        #10
        pd_rd_out = 0;
        pd_valid_in = 0;

        #20
        pd_prefetch_queue_free_slots[1] -= 1; // 0

        #10
        pd_rd_out = 1;
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 3;

        #10
        pd_rd_out = 1;
        pd_valid_in = 0;

        #30
        pd_rd_out = 1;

        #30
        pd_prefetch_queue_free_slots[1] += 1; // 1

        #40
        pd_prefetch_queue_free_slots[1] += 1; // 2

        #40
        pd_prefetch_queue_free_slots[1] += 1; // 3

        #20
        pd_rd_out = 0;

        #20
        pd_prefetch_queue_free_slots[1] += 1; // 4

        #10
        pd_rd_out = 1;

        #10
        pd_rd_out = 0;

        #30
        pd_rd_out = 1; 

        #1000;
        $finish;
    end

endmodule
