`timescale 1ns / 1ps

module pd_arbitrator_tb(

    );

    parameter PD_WIDTH = 128;
    parameter PREFETCH_PD_ADDR_WIDTH = 2;

    reg clk;
    reg rst_n;

    reg [PD_WIDTH-1:0] pd_in_0;
    reg pd_valid_in_0;
    wire pd_rd_in_0;

    reg [PD_WIDTH-1:0] pd_in_1;
    reg pd_valid_in_1;
    wire pd_rd_in_1;

    wire [PD_WIDTH-1:0] pd_out;
    wire pd_valid_out;
    reg pd_rd_out;

    reg [PREFETCH_PD_ADDR_WIDTH:0] pd_prefetch_queue_free_slots_0;
    reg [PREFETCH_PD_ADDR_WIDTH:0] pd_prefetch_queue_free_slots_1;

    wire port_sched;

    pd_arbitrator #(
        .PD_WIDTH(PD_WIDTH),
        .PREFETCH_PD_ADDR_WIDTH(PREFETCH_PD_ADDR_WIDTH),
        .LEVEL(0)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
        .pd_in_0(pd_in_0),
        .pd_valid_in_0(pd_valid_in_0),
        .pd_rd_in_0(pd_rd_in_0),
        .pd_in_1(pd_in_1),
        .pd_valid_in_1(pd_valid_in_1),
        .pd_rd_in_1(pd_rd_in_1),
        .pd_out(pd_out),
        .pd_valid_out(pd_valid_out),
        .pd_rd_out(pd_rd_out),
        .pd_prefetch_queue_free_slots_0(pd_prefetch_queue_free_slots_0),
        .pd_prefetch_queue_free_slots_1(pd_prefetch_queue_free_slots_1),
        .port_sched(port_sched)
    );

    initial begin
        $dumpfile("pd_arbitrator_tb.vcd");
        $dumpvars(0, pd_arbitrator_tb);
    end

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        rst_n = 0;
        pd_rd_out = 1;
        pd_prefetch_queue_free_slots_0 = 4;
        pd_prefetch_queue_free_slots_1 = 4;
        pd_valid_in_0 = 0;
        pd_valid_in_1 = 0;
        pd_in_0 = 0;
        pd_in_1 = 0;

        #11
        rst_n = 1;

        #10
        pd_in_0 = 1;
        pd_valid_in_0 = 1;

        #10
        pd_valid_in_0 = 0;
        pd_prefetch_queue_free_slots_0 = 3;

        #10
        pd_in_1 = 2;
        pd_valid_in_1 = 1;

        #10
        pd_valid_in_1 = 0;
        pd_prefetch_queue_free_slots_1 = 3;

        #10
        pd_in_0 = 3;
        pd_valid_in_0 = 1;

        #10
        pd_valid_in_0 = 0;
        pd_prefetch_queue_free_slots_0 = 2;
        pd_in_1 = 4;
        pd_valid_in_1 = 1;

        #10
        pd_prefetch_queue_free_slots_1 = 2;

        pd_in_0 = 5;
        pd_valid_in_0 = 1;

        pd_in_1 = 6;
        pd_valid_in_1 = 1;

        #10
        pd_in_0 = 7;
        pd_valid_in_0 = 1;
        pd_prefetch_queue_free_slots_0 = 1;

        pd_in_1 = 8;
        pd_valid_in_1 = 1;

        #10
        pd_prefetch_queue_free_slots_1 = 1;
        pd_valid_in_1 = 0;

        #20
        pd_prefetch_queue_free_slots_1 = 3;

        #10
        pd_prefetch_queue_free_slots_0 = 3;

        #10
        pd_valid_in_0 = 0;
        
        #10
        pd_rd_out = 0;

        #10
        pd_in_0 = 9;
        pd_valid_in_0 = 1;
        pd_in_1 = 10;
        pd_valid_in_1 = 1;

        #10
        pd_valid_in_0 = 0;
        pd_valid_in_1 = 0;

        #10
        pd_rd_out = 1;

        #1000;
        $finish;
    end

endmodule
