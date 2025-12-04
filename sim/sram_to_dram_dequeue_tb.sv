`timescale 1ns / 1ps

module sram_to_dram_dequeue_tb (

);
    
    parameter PD_WIDTH = 40;
    parameter CELL_NUM_WIDTH = 5;
    parameter SRAM_ADDR_WIDTH = 12;
    parameter PORT_NUM = 16;
    parameter PORT_WIDTH = 4;

    // clock and reset
    reg clk;
    reg rst_n;
    // pd in
    wire [PD_WIDTH-1:0] pd_in;
    reg pd_valid_in;
    wire pd_in_rd;
    // sram dequeue
    wire sram_read_to_dram;
    reg sram_read_to_dram_rd;
    wire [PORT_WIDTH-1:0] sram_dequeue_dram_port;
    wire [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer;
    wire sram_read_to_dram_first;
    wire sram_dequeue_dram;
    // start signal
    wire running;

    // make pd
    reg [CELL_NUM_WIDTH-1:0] cell_num_in = 3;
    reg [PORT_WIDTH-1:0] port_in;
    reg location_in = 0;
    reg [SRAM_ADDR_WIDTH-1:0] start_buffer_in;

    assign pd_in = {start_buffer_in, location_in, port_in, cell_num_in}; 

    sram_to_dram_dequeue #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pd in
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_in_rd(pd_in_rd),
        // sram dequeue
        .sram_read_to_dram(sram_read_to_dram),
        .sram_read_to_dram_rd(sram_read_to_dram_rd),
        .sram_dequeue_dram_port(sram_dequeue_dram_port),
        .sram_dequeue_dram_start_buffer(sram_dequeue_dram_start_buffer),
        .sram_read_to_dram_first(sram_read_to_dram_first),
        .sram_dequeue_dram(sram_dequeue_dram),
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
        $dumpfile("sram_to_dram_dequeue_tb.vcd");
        $dumpvars(0, sram_to_dram_dequeue_tb);
    end

    initial begin
        rst_n = 0;
        pd_valid_in = 0;
        sram_read_to_dram_rd = 1;

        #11
        rst_n = 1;

        #10
        fork
            begin
                pd_valid_in = 1;
                port_in = 0;
                start_buffer_in = 0;
                #10;
                pd_valid_in = 0;

                #40;
                pd_valid_in = 1;
                port_in = 1;
                start_buffer_in = 12;
                #10;
                repeat(9) begin
                   pd_valid_in = 1;
                   start_buffer_in += 3;
                   #30; 
                end
                pd_valid_in = 0;
                #60;
                pd_valid_in = 1;
                port_in = 1;
                start_buffer_in = 100;
                #10;
                pd_valid_in = 0;
            end

            begin
                #400
                repeat (6) begin
                    sram_read_to_dram_rd = 0;
                    #10;
                    sram_read_to_dram_rd = 1;
                    #10;
                end
            end
        join
    end

endmodule